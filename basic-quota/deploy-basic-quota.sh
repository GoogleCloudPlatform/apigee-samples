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

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="basic-quota"
DEV_EMAIL="basic-quota_apigeesamples@acme.com"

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

ensure_product() {
  local name="$1"
  local quota="$2"
  local interval="$3"
  local unit="$4"
  if apigeecli products get --name "$name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Updating API Product $name..."
    apigeecli products update \
      --name "$name" \
      --display-name "$name" \
      --opgrp "$SCRIPT_DIR/basic-quota-product-ops.json" \
      --envs "$APIGEE_ENV" \
      --approval auto \
      --quota "$quota" \
      --interval "$interval" \
      --unit "$unit" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  else
    echo "Creating API Product $name..."
    apigeecli products create \
      --name "$name" \
      --display-name "$name" \
      --opgrp "$SCRIPT_DIR/basic-quota-product-ops.json" \
      --envs "$APIGEE_ENV" \
      --approval auto \
      --quota "$quota" \
      --interval "$interval" \
      --unit "$unit" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  fi
}

ensure_product "basic-quota-trial" "10" "1" "minute"
ensure_product "basic-quota-premium" "1000" "1" "hour"

if ! apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Creating developer $DEV_EMAIL..."
  apigeecli developers create \
    --user testuser \
    --email "$DEV_EMAIL" \
    --first Test \
    --last User \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
else
  echo "Reusing existing developer $DEV_EMAIL..."
fi

ensure_app() {
  local app_name="$1"
  local prod_name="$2"
  local existing
  existing=$(apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
  if ! printf '%s' "$existing" | jq -e --arg a "$app_name" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
    echo "Creating developer app $app_name..."
    apigeecli apps create \
      --name "$app_name" \
      --email "$DEV_EMAIL" \
      --prods "$prod_name" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  else
    echo "Reusing existing developer app $app_name..."
  fi
}

ensure_app "basic-quota-trial-app" "basic-quota-trial"
ensure_app "basic-quota-premium-app" "basic-quota-premium"

CLIENT_ID_1=$(apigeecli apps get --name basic-quota-trial-app --org "$PROJECT" --token "$TOKEN" --disable-check |
  jq -r 'if type == "array" then (.[0].credentials[0].consumerKey // empty) else empty end')
CLIENT_ID_2=$(apigeecli apps get --name basic-quota-premium-app --org "$PROJECT" --token "$TOKEN" --disable-check |
  jq -r 'if type == "array" then (.[0].credentials[0].consumerKey // empty) else empty end')

if [ -z "$CLIENT_ID_1" ] || [ -z "$CLIENT_ID_2" ]; then
  echo "Failed to retrieve consumer keys for trial or premium apps." >&2
  exit 1
fi

export CLIENT_ID_1
export CLIENT_ID_2

"$SCRIPT_DIR/test/smoke.sh"

PROXY_URL="https://${APIGEE_HOST%/}/v1/samples/basic-quota"
echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Your Proxy URL is: $PROXY_URL"
echo "Trial app key is: $CLIENT_ID_1"
echo "Premium app key is: $CLIENT_ID_2"
echo " "
echo "-----------------------------"
echo " "
echo "To call the API, pass a key in the x-apikey header:"
echo " "
echo "curl -i -H \"x-apikey: $CLIENT_ID_1\" \"$PROXY_URL\""
echo "curl -i -H \"x-apikey: $CLIENT_ID_2\" \"$PROXY_URL\""
