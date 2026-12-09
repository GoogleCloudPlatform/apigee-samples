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

for var in PROJECT_ID APIGEE_ENV MICROSERVICE_PATH LEGACY_PATH; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for url_var in MICROSERVICE_PATH LEGACY_PATH; do
  if [[ "${!url_var}" != https://* ]]; then
    echo "$url_var must start with https:// (got: ${!url_var})" >&2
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
PROXY_NAME="custom-routing"
KVM_NAME="routing-rules"
SAMPLE_KVM_FILE="$SCRIPT_DIR/proxy__custom-routing__routing-rules__kvmfile__0.json_sample"

gcloud config set project "$PROJECT_ID"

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

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
cp -r "$SCRIPT_DIR/features" "$TMP_DIR/features"
awk -v micro="$MICROSERVICE_PATH" -v legacy="$LEGACY_PATH" '
  { sub(/\r$/, "") }
  /^[[:space:]]*-[[:space:]]*name:[[:space:]]*MicroserviceTargetUrl[[:space:]]*$/ { in_param = "micro"; print; next }
  /^[[:space:]]*-[[:space:]]*name:[[:space:]]*LegacyTargetUrl[[:space:]]*$/ { in_param = "legacy"; print; next }
  in_param == "micro" && /^[[:space:]]*default:/ {
    match($0, /^[[:space:]]*/)
    print substr($0, 1, RLENGTH) "default: " micro
    in_param = ""
    next
  }
  in_param == "legacy" && /^[[:space:]]*default:/ {
    match($0, /^[[:space:]]*/)
    print substr($0, 1, RLENGTH) "default: " legacy
    in_param = ""
    next
  }
  { print }
' "$SCRIPT_DIR/template.yaml" >"$TMP_DIR/template.yaml"

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$PROJECT_ID" \
  --from-template="$TMP_DIR/template.yaml" \
  --format="value(revision)")

gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT_ID" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to reach READY state..."
READY=false
attempts=0
while ((attempts < 60)); do
  STATE=$(gcloud apigee deployments describe "$REV" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT_ID" \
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

echo "Ensuring proxy-scoped KVM $KVM_NAME exists..."
EXISTING_KVMS=$(apigeecli kvms list -p "$PROXY_NAME" -o "$PROJECT_ID" -t "$TOKEN" --disable-check 2>/dev/null || echo "[]")
if ! printf '%s' "$EXISTING_KVMS" | jq -e --arg k "$KVM_NAME" 'type == "array" and any(.[]; . == $k)' >/dev/null 2>&1; then
  apigeecli kvms create -p "$PROXY_NAME" -n "$KVM_NAME" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null
else
  echo "Reusing existing KVM $KVM_NAME..."
fi

echo "Syncing sample routing rules from $(basename "$SAMPLE_KVM_FILE")..."
EXISTING_ENTRIES=$(apigeecli kvms entries list -p "$PROXY_NAME" -m "$KVM_NAME" -o "$PROJECT_ID" -t "$TOKEN" --disable-check 2>/dev/null || echo "{}")
while IFS=$'\t' read -r entry_key entry_val; do
  if printf '%s' "$EXISTING_ENTRIES" | jq -e --arg k "$entry_key" --arg v "$entry_val" '(.keyValueEntries // []) | any(.[]; .name == $k and .value == $v)' >/dev/null 2>&1; then
    continue
  elif printf '%s' "$EXISTING_ENTRIES" | jq -e --arg k "$entry_key" '(.keyValueEntries // []) | any(.[]; .name == $k)' >/dev/null 2>&1; then
    if [[ "$entry_key" != */* ]]; then
      apigeecli kvms entries update -p "$PROXY_NAME" -m "$KVM_NAME" -k "$entry_key" -l "$entry_val" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null
    else
      echo "Skipping update for existing slash-delimited KVM key '$entry_key' (recreate KVM to change value)."
    fi
  else
    apigeecli kvms entries create -p "$PROXY_NAME" -m "$KVM_NAME" -k "$entry_key" -l "$entry_val" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null
  fi
done < <(jq -r '.keyValueEntries[] | [.name, .value] | @tsv' "$SAMPLE_KVM_FILE")

if [ -n "${APIGEE_HOST:-}" ]; then
  "$SCRIPT_DIR/test/smoke.sh"
fi

echo " "
echo "Proxy $PROXY_NAME and KVM $KVM_NAME are deployed and seeded with sample routing rules."
echo " "
if [ -n "${APIGEE_HOST:-}" ]; then
  BASE_URL="https://${APIGEE_HOST%/}/v1/samples/$PROXY_NAME"
  echo "Try the following requests:"
  echo "  curl -i \"$BASE_URL/invalid-path\""
  echo "  curl -i \"$BASE_URL/migrated\""
  echo "  curl -i \"$BASE_URL/still/legacy\""
fi
echo "DONE"
