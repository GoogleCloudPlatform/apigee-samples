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
PRODUCT_NAME="oauth-client-credentials-product"
DEV_EMAIL="oauth-client-credentials_apigeesamples@acme.com"
APP_NAME="oauth-client-credentials-app"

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

if apigeecli products get --name "$PRODUCT_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Updating API Product $PRODUCT_NAME..."
  apigeecli products update \
    --name "$PRODUCT_NAME" \
    --display-name "$PRODUCT_NAME" \
    --opgrp "$SCRIPT_DIR/oauth-client-credentials-product-ops.json" \
    --envs "$APIGEE_ENV" \
    --approval auto \
    --quota 10 \
    --interval 1 \
    --unit minute \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
else
  echo "Creating API Product $PRODUCT_NAME..."
  apigeecli products create \
    --name "$PRODUCT_NAME" \
    --display-name "$PRODUCT_NAME" \
    --opgrp "$SCRIPT_DIR/oauth-client-credentials-product-ops.json" \
    --envs "$APIGEE_ENV" \
    --approval auto \
    --quota 10 \
    --interval 1 \
    --unit minute \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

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

EXISTING_APP=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
if ! printf '%s' "$EXISTING_APP" | jq -e --arg a "$APP_NAME" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
  echo "Creating developer app $APP_NAME..."
  apigeecli apps create \
    --name "$APP_NAME" \
    --email "$DEV_EMAIL" \
    --prods "$PRODUCT_NAME" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
else
  echo "Reusing existing developer app $APP_NAME..."
fi

APP_JSON=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check)
APP_CLIENT_ID=$(printf '%s' "$APP_JSON" | jq -r 'if type == "array" then (.[0].credentials[0].consumerKey // empty) else empty end')
APP_CLIENT_SECRET=$(printf '%s' "$APP_JSON" | jq -r 'if type == "array" then (.[0].credentials[0].consumerSecret // empty) else empty end')

if [ -z "$APP_CLIENT_ID" ] || [ -z "$APP_CLIENT_SECRET" ]; then
  echo "Failed to retrieve credentials for app $APP_NAME." >&2
  exit 1
fi

export PROXY_URL="${APIGEE_HOST%/}/v1/samples/$PROXY_NAME"
export APP_CLIENT_ID
export APP_CLIENT_SECRET

"$SCRIPT_DIR/test/smoke.sh"

echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Your Proxy URL is: https://$PROXY_URL"
echo "Your app client id is: $APP_CLIENT_ID"
echo "Your app client secret is: $APP_CLIENT_SECRET"
echo " "
echo "-----------------------------"
echo " "
echo "To obtain a short-lived opaque access token using the token endpoint:"
echo " "
echo "curl -i -X POST \"https://$PROXY_URL/token\" -u \"$APP_CLIENT_ID:$APP_CLIENT_SECRET\" -d \"grant_type=client_credentials\""
echo " "
echo "Then call the protected resource with the access_token:"
echo " "
echo "curl -i \"https://$PROXY_URL/resource\" -H \"Authorization: Bearer <access_token>\""
echo " "
