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
PROXY_NAME="apiproduct-operations"
OAUTH_CC_PROXY_NAME="apiproduct-operations-oauth2"
DEVELOPER_EMAIL="${PROXY_NAME}-apigeesamples@acme.com"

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

import_and_deploy_proxy() {
  local proxy_name="$1"
  local template_path="$SCRIPT_DIR/proxies/${proxy_name}/template.yaml"
  echo "Importing and deploying $proxy_name from Apigee Feature Template..."
  local rev
  rev=$(gcloud apigee apis import "$proxy_name" \
    --organization="$PROJECT" \
    --from-template="$template_path" \
    --format="value(revision)")

  gcloud apigee apis deploy "$rev" \
    --api="$proxy_name" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT" \
    --override

  echo "Waiting for $proxy_name revision $rev to reach READY state..."
  local ready=false
  local attempts=0
  local state
  while ((attempts < 60)); do
    state=$(gcloud apigee deployments describe "$rev" \
      --api="$proxy_name" \
      --environment="$APIGEE_ENV" \
      --organization="$PROJECT" \
      --format="value(state)" 2>/dev/null || true)
    if [ "$state" = "READY" ]; then
      ready=true
      break
    elif [ "$state" = "ERROR" ] || [ "$state" = "FAILED" ]; then
      echo "Deployment of $proxy_name revision $rev failed with state: $state." >&2
      exit 1
    fi
    sleep 2
    attempts=$((attempts + 1))
  done

  if [ "$ready" != "true" ]; then
    echo "Timed out waiting for $proxy_name revision $rev to become READY." >&2
    exit 1
  fi
}

ensure_apiproduct() {
  local product_name="$1"
  local ops_file="$SCRIPT_DIR/configuration-data/operations-defn-${product_name}.json"
  if [ ! -f "$ops_file" ]; then
    echo "Missing operations definition file: $ops_file" >&2
    exit 1
  fi
  if apigeecli products get --name "$product_name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Updating API Product $product_name..."
    apigeecli products update \
      --name "$product_name" \
      --display-name "$product_name" \
      --opgrp "$ops_file" \
      --envs "$APIGEE_ENV" \
      --approval auto \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  else
    echo "Creating API Product $product_name..."
    apigeecli products create \
      --name "$product_name" \
      --display-name "$product_name" \
      --opgrp "$ops_file" \
      --envs "$APIGEE_ENV" \
      --approval auto \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  fi
}

ensure_app() {
  local product_name="$1"
  local app_name="${product_name}-app"
  local existing
  existing=$(apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
  if ! printf '%s' "$existing" | jq -e --arg a "$app_name" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
    echo "Creating developer app $app_name..."
    apigeecli apps create \
      --name "$app_name" \
      --email "$DEVELOPER_EMAIL" \
      --prods "$product_name" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  else
    echo "Reusing existing developer app $app_name..."
  fi
}

get_app_credential() {
  local app_name="$1"
  local field="$2"
  apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check |
    jq -r --arg f "$field" 'if type == "array" then (try (.[0].credentials[0][$f] // empty) catch empty) else empty end'
}

import_and_deploy_proxy "$PROXY_NAME"
import_and_deploy_proxy "$OAUTH_CC_PROXY_NAME"

ensure_apiproduct "apiproduct-operations-viewer"
ensure_apiproduct "apiproduct-operations-creator"
ensure_apiproduct "apiproduct-operations-admin"

if ! apigeecli developers get --email "$DEVELOPER_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Creating developer $DEVELOPER_EMAIL..."
  apigeecli developers create \
    --user "$DEVELOPER_EMAIL" \
    --email "$DEVELOPER_EMAIL" \
    --first APIProduct \
    --last SampleDeveloper \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
else
  echo "Reusing existing developer $DEVELOPER_EMAIL..."
fi

ensure_app "apiproduct-operations-viewer"
ensure_app "apiproduct-operations-creator"
ensure_app "apiproduct-operations-admin"

VIEWER_CLIENT_ID=$(get_app_credential "apiproduct-operations-viewer-app" "consumerKey")
VIEWER_CLIENT_SECRET=$(get_app_credential "apiproduct-operations-viewer-app" "consumerSecret")
CREATOR_CLIENT_ID=$(get_app_credential "apiproduct-operations-creator-app" "consumerKey")
CREATOR_CLIENT_SECRET=$(get_app_credential "apiproduct-operations-creator-app" "consumerSecret")
ADMIN_CLIENT_ID=$(get_app_credential "apiproduct-operations-admin-app" "consumerKey")
ADMIN_CLIENT_SECRET=$(get_app_credential "apiproduct-operations-admin-app" "consumerSecret")

for cred in VIEWER_CLIENT_ID VIEWER_CLIENT_SECRET CREATOR_CLIENT_ID CREATOR_CLIENT_SECRET ADMIN_CLIENT_ID ADMIN_CLIENT_SECRET; do
  if [ -z "${!cred}" ]; then
    echo "Failed to retrieve $cred." >&2
    exit 1
  fi
done

export SAMPLE_PROXY_BASEPATH="/v1/samples/$PROXY_NAME"
export VIEWER_CLIENT_ID
export CREATOR_CLIENT_ID
export ADMIN_CLIENT_ID
export VIEWER_CLIENT_SECRET
export CREATOR_CLIENT_SECRET
export ADMIN_CLIENT_SECRET

"$SCRIPT_DIR/test/smoke.sh"

echo " "
echo "All the Apigee artifacts are successfully deployed."
echo " "
echo "Copy/paste these statements into your shell to set variables for the"
echo "API keys and secrets. You need the CLIENT_SECRET variables only if you"
echo "will be using the access token examples."
echo " "
echo "  export VIEWER_CLIENT_ID=$VIEWER_CLIENT_ID"
echo "  export CREATOR_CLIENT_ID=$CREATOR_CLIENT_ID"
echo "  export ADMIN_CLIENT_ID=$ADMIN_CLIENT_ID"
echo ""
echo "  export VIEWER_CLIENT_SECRET=$VIEWER_CLIENT_SECRET"
echo "  export CREATOR_CLIENT_SECRET=$CREATOR_CLIENT_SECRET"
echo "  export ADMIN_CLIENT_SECRET=$ADMIN_CLIENT_SECRET"
echo " "
echo "-----------------------------"
echo " "
echo "To call the API manually, set the variables above and run:"
echo " "
echo "curl -i -X GET \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/apikey/users\" -H \"APIKEY:\$VIEWER_CLIENT_ID\""
echo "curl -i -X GET \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/apikey/users\" -H \"APIKEY:\$CREATOR_CLIENT_ID\""
echo "curl -i -X POST \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/apikey/users\" -d '' -H \"APIKEY:\$VIEWER_CLIENT_ID\""
echo "curl -i -X POST \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/apikey/users\" -d '' -H \"APIKEY:\$CREATOR_CLIENT_ID\""
echo " "
