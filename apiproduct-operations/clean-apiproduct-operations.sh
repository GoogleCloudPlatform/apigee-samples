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

if [ -z "${PROJECT:-}" ]; then
  echo "No PROJECT variable set" >&2
  exit 1
fi

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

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

if DEV_JSON=$(apigeecli developers get --email "$DEVELOPER_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null); then
  DEVELOPER_ID=$(printf '%s' "$DEV_JSON" | jq -r '.developerId // empty')
  if [ -n "$DEVELOPER_ID" ]; then
    for apptype in viewer creator admin; do
      app_name="apiproduct-operations-${apptype}-app"
      EXISTING=$(apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
      if printf '%s' "$EXISTING" | jq -e --arg a "$app_name" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
        echo "Deleting developer app $app_name..."
        apigeecli apps delete --id "$DEVELOPER_ID" --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
      fi
    done
  fi
  echo "Deleting developer $DEVELOPER_EMAIL..."
  apigeecli developers delete --email "$DEVELOPER_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
else
  echo "Developer $DEVELOPER_EMAIL does not exist."
fi

for apptype in viewer creator admin; do
  product_name="apiproduct-operations-${apptype}"
  if apigeecli products get --name "$product_name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Deleting API product $product_name..."
    apigeecli products delete --name "$product_name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
  else
    echo "API product $product_name does not exist."
  fi
done

delete_proxy() {
  local proxy_name="$1"
  if gcloud apigee apis describe "$proxy_name" --organization="$PROJECT" >/dev/null 2>&1; then
    echo "Checking active deployments for $proxy_name..."
    local deployments
    deployments=$(gcloud apigee deployments list \
      --api="$proxy_name" \
      --organization="$PROJECT" \
      --format="csv[no-heading](environment,revision)" 2>/dev/null || true)
    if [ -n "$deployments" ]; then
      while IFS=, read -r env rev; do
        if [ -n "$env" ] && [ -n "$rev" ]; then
          echo "Undeploying $proxy_name revision $rev from environment $env..."
          gcloud apigee apis undeploy "$rev" \
            --api="$proxy_name" \
            --environment="$env" \
            --organization="$PROJECT"
        fi
      done <<<"$deployments"
    fi
    echo "Deleting proxy $proxy_name..."
    gcloud apigee apis delete "$proxy_name" --organization="$PROJECT" --quiet
  else
    echo "Proxy $proxy_name does not exist."
  fi
}

delete_proxy "$PROXY_NAME"
delete_proxy "$OAUTH_CC_PROXY_NAME"

echo "Cleanup complete!"
