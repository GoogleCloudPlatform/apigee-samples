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

for var in PROJECT APIGEE_ENV; do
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

PROXY_NAME="sample-authorize-idp-access-tokens"
MOCK_PROXY_NAME="authorization-server-mock"
PRODUCT_NAME="authz-idp-acccess-tokens-sample-product"
DEV_EMAIL="authz-idp-acccess-tokens_apigeesamples@acme.com"
APP_NAME="authz-idp-acccess-tokens-sample-app"
MOCK_KVM_NAME="mock-oidc-keys"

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

if DEV_JSON=$(apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null); then
  DEVELOPER_ID=$(printf '%s' "$DEV_JSON" | jq -r '.developerId // empty')
  if [ -n "$DEVELOPER_ID" ]; then
    EXISTING_APP=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
    if printf '%s' "$EXISTING_APP" | jq -e --arg a "$APP_NAME" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
      echo "Deleting developer app $APP_NAME..."
      apigeecli apps delete --id "$DEVELOPER_ID" --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
    fi
  fi
  echo "Deleting developer $DEV_EMAIL..."
  apigeecli developers delete --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
else
  echo "Developer $DEV_EMAIL does not exist."
fi

if apigeecli products get --name "$PRODUCT_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Deleting API product $PRODUCT_NAME..."
  apigeecli products delete --name "$PRODUCT_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
else
  echo "API product $PRODUCT_NAME does not exist."
fi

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
delete_proxy "$MOCK_PROXY_NAME"

EXISTING_RES=$(apigeecli res list --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
for res_name in idp_configuration mock_configuration; do
  if printf '%s' "$EXISTING_RES" | jq -e --arg n "$res_name" '(.resourceFile // []) | any(.[]; .name == $n and .type == "properties")' >/dev/null 2>&1; then
    echo "Deleting environment property set $res_name..."
    apigeecli res delete --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --name "$res_name" --type properties --disable-check >/dev/null
  else
    echo "Environment property set $res_name does not exist."
  fi
done

EXISTING_KVMS=$(apigeecli kvms list --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "[]")
if printf '%s' "$EXISTING_KVMS" | jq -e --arg k "$MOCK_KVM_NAME" 'type == "array" and any(.[]; . == $k)' >/dev/null 2>&1; then
  echo "Deleting environment KVM $MOCK_KVM_NAME..."
  apigeecli kvms delete --org "$PROJECT" --env "$APIGEE_ENV" --name "$MOCK_KVM_NAME" --token "$TOKEN" --disable-check >/dev/null
else
  echo "KVM $MOCK_KVM_NAME does not exist."
fi

echo "Cleanup complete!"
