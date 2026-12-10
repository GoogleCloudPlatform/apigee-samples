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
PROXY_NAME="oauth-client-credentials"
DEV_EMAIL="oauth-client-credentials_apigeesamples@acme.com"
PROD_READ="oauth-client-credentials-read-product"
PROD_WRITE="oauth-client-credentials-write-product"
APP_NAME_READ_SCOPE="oauth-client-credentials-read-app"
APP_NAME_WRITE_SCOPE="oauth-client-credentials-write-app"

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

ensure_scoped_product() {
  local name="$1"
  shift
  local scope_flags=("$@")
  if apigeecli products get --name "$name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Updating API Product $name..."
    apigeecli products update \
      --name "$name" \
      --display-name "$name" \
      --opgrp "$SCRIPT_DIR/oauth-client-credentials-product-ops.json" \
      --envs "$APIGEE_ENV" \
      --approval auto \
      --quota 10 \
      --interval 1 \
      --unit minute \
      "${scope_flags[@]}" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  else
    echo "Creating API Product $name..."
    apigeecli products create \
      --name "$name" \
      --display-name "$name" \
      --opgrp "$SCRIPT_DIR/oauth-client-credentials-product-ops.json" \
      --envs "$APIGEE_ENV" \
      --approval auto \
      --quota 10 \
      --interval 1 \
      --unit minute \
      "${scope_flags[@]}" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  fi
}

ensure_scoped_product "$PROD_READ" --scopes "read"
ensure_scoped_product "$PROD_WRITE" --scopes "read" --scopes "write"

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

ensure_app "$APP_NAME_READ_SCOPE" "$PROD_READ"
ensure_app "$APP_NAME_WRITE_SCOPE" "$PROD_WRITE"

get_app_cred() {
  local app_name="$1"
  local field="$2"
  apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check |
    jq -r --arg f "$field" 'if type == "array" then (.[0].credentials[0][$f] // empty) else empty end'
}

APP_READ_SCOPE_CLIENT_ID=$(get_app_cred "$APP_NAME_READ_SCOPE" "consumerKey")
APP_READ_SCOPE_CLIENT_SECRET=$(get_app_cred "$APP_NAME_READ_SCOPE" "consumerSecret")
APP_WRITE_SCOPE_CLIENT_ID=$(get_app_cred "$APP_NAME_WRITE_SCOPE" "consumerKey")
APP_WRITE_SCOPE_CLIENT_SECRET=$(get_app_cred "$APP_NAME_WRITE_SCOPE" "consumerSecret")

for cred in APP_READ_SCOPE_CLIENT_ID APP_READ_SCOPE_CLIENT_SECRET APP_WRITE_SCOPE_CLIENT_ID APP_WRITE_SCOPE_CLIENT_SECRET; do
  if [ -z "${!cred}" ]; then
    echo "Failed to retrieve $cred." >&2
    exit 1
  fi
done

export PROXY_URL="${APIGEE_HOST%/}/v1/samples/$PROXY_NAME"
export APP_READ_SCOPE_CLIENT_ID
export APP_READ_SCOPE_CLIENT_SECRET
export APP_WRITE_SCOPE_CLIENT_ID
export APP_WRITE_SCOPE_CLIENT_SECRET

"$SCRIPT_DIR/test/smoke.sh"

echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Proxy URL: https://$PROXY_URL"
echo "Apigee Debug: https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT}"
echo "Apigee Develop: https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/develop/${REV}?project=${PROJECT}"
echo " "
echo "Read-scope app client id: $APP_READ_SCOPE_CLIENT_ID"
echo "Read-scope app client secret: $APP_READ_SCOPE_CLIENT_SECRET"
echo "Write-scope app client id: $APP_WRITE_SCOPE_CLIENT_ID"
echo "Write-scope app client secret: $APP_WRITE_SCOPE_CLIENT_SECRET"
echo " "
echo "-----------------------------"
echo " "
echo "To obtain a default (read) access token:"
echo "curl -sS -X POST \"https://$PROXY_URL/token\" -u \"$APP_READ_SCOPE_CLIENT_ID:$APP_READ_SCOPE_CLIENT_SECRET\" -d \"grant_type=client_credentials\""
echo " "
echo "To obtain a write-scoped access token:"
echo "curl -sS -X POST \"https://$PROXY_URL/token\" -u \"$APP_WRITE_SCOPE_CLIENT_ID:$APP_WRITE_SCOPE_CLIENT_SECRET\" -d \"grant_type=client_credentials&scope=write\""
echo " "
