#!/bin/bash
set -euo pipefail

# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

for var in PROJECT APIGEE_ENV APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud curl jq openssl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="json-web-tokens"
KVM_NAME="jwt-keys"

gcloud config set project "$PROJECT"

if ! command -v apigeecli >/dev/null 2>&1; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if ! command -v apigeecli >/dev/null 2>&1; then
    echo "Installing apigeecli..."
    curl -fsS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  fi
fi

# Prefer ADC token for third-party REST clients (compatible with CBA-enforced orgs),
# falling back to the active gcloud user token when ADC is not configured.
TOKEN="${APIGEE_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

echo "Ensuring encrypted environment KVM $KVM_NAME exists..."
EXISTING_KVMS=$(apigeecli kvms list --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "[]")
if ! printf '%s' "$EXISTING_KVMS" | jq -e --arg k "$KVM_NAME" 'type == "array" and any(.[]; . == $k)' >/dev/null 2>&1; then
  apigeecli kvms create --org "$PROJECT" --env "$APIGEE_ENV" --name "$KVM_NAME" --token "$TOKEN" --disable-check >/dev/null
else
  echo "Reusing existing KVM $KVM_NAME..."
fi

EXISTING_ENTRIES=$(apigeecli kvms entries list --org "$PROJECT" --env "$APIGEE_ENV" --map "$KVM_NAME" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
HAS_PRIV=$(printf '%s' "$EXISTING_ENTRIES" | jq -r 'if type == "object" and (.keyValueEntries | type == "array") then any(.keyValueEntries[]; .name == "rsa_privatekey") else false end')
HAS_PUB=$(printf '%s' "$EXISTING_ENTRIES" | jq -r 'if type == "object" and (.keyValueEntries | type == "array") then any(.keyValueEntries[]; .name == "rsa_publickey") else false end')

if [ "$HAS_PRIV" != "true" ] || [ "$HAS_PUB" != "true" ]; then
  KEY_DIR=$(mktemp -d)
  chmod 700 "$KEY_DIR"
  trap 'rm -rf "$KEY_DIR"' EXIT

  echo "Generating RSA-2048 keypair in temporary directory..."
  openssl genrsa -out "$KEY_DIR/private.pem" 2048 2>/dev/null
  openssl rsa -in "$KEY_DIR/private.pem" -pubout -out "$KEY_DIR/public.pem" 2>/dev/null

  PRIV_PEM=$(cat "$KEY_DIR/private.pem")
  PUB_PEM=$(cat "$KEY_DIR/public.pem")

  if [ "$HAS_PRIV" = "true" ]; then
    apigeecli kvms entries update --org "$PROJECT" --env "$APIGEE_ENV" --map "$KVM_NAME" --key rsa_privatekey --value "$PRIV_PEM" --token "$TOKEN" --disable-check >/dev/null
  else
    apigeecli kvms entries create --org "$PROJECT" --env "$APIGEE_ENV" --map "$KVM_NAME" --key rsa_privatekey --value "$PRIV_PEM" --token "$TOKEN" --disable-check >/dev/null
  fi

  if [ "$HAS_PUB" = "true" ]; then
    apigeecli kvms entries update --org "$PROJECT" --env "$APIGEE_ENV" --map "$KVM_NAME" --key rsa_publickey --value "$PUB_PEM" --token "$TOKEN" --disable-check >/dev/null
  else
    apigeecli kvms entries create --org "$PROJECT" --env "$APIGEE_ENV" --map "$KVM_NAME" --key rsa_publickey --value "$PUB_PEM" --token "$TOKEN" --disable-check >/dev/null
  fi
else
  echo "Reusing existing RSA keypair in KVM $KVM_NAME..."
fi

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$PROJECT" \
  --from-template="$SCRIPT_DIR/template.yaml" \
  --format="value(revision)")

gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to reach READY state..."
READY=false
attempts=0
while ((attempts < 60)); do
  STATE=$(gcloud apigee deployments describe "$REV" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT" \
    --format="value(state)" 2>/dev/null || true)
  if [ "$STATE" = "READY" ]; then
    READY=true
    break
  elif [ "$STATE" = "ERROR" ] || [ "$STATE" = "FAILED" ]; then
    echo "Deployment of $PROXY_NAME revision $REV failed with state: $STATE." >&2
    exit 1
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV to become READY." >&2
  exit 1
fi

export PROXY_URL="${APIGEE_HOST%/}/v1/samples/$PROXY_NAME"

"$SCRIPT_DIR/test/smoke.sh"

echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Your Proxy URL is: https://$PROXY_URL"
echo "Run:"
echo "export PROXY_URL=\"$PROXY_URL\""
echo "----------------------------------------------------------------"
echo " "
echo "Generate a signed JWT:"
echo "curl -i -X POST \"https://$PROXY_URL/generate-signed\""
echo " "
echo "Verify a signed JWT:"
echo "curl -i -X POST \"https://$PROXY_URL/verify-signed\" -H 'Content-Type: application/x-www-form-urlencoded' --data-urlencode 'JWT=<JWT>'"
echo " "
echo "Generate an encrypted JWT:"
echo "curl -i -X POST \"https://$PROXY_URL/generate-encrypted\""
echo " "
echo "Verify an encrypted JWT:"
echo "curl -i -X POST \"https://$PROXY_URL/verify-encrypted\" -H 'Content-Type: application/x-www-form-urlencoded' --data-urlencode 'JWT=<JWT>'"
echo " "
