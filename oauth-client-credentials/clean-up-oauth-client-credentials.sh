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

PROXY_NAME="oauth-client-credentials"
DEV_EMAIL="oauth-client-credentials_apigeesamples@acme.com"
PROD_READ="oauth-client-credentials-read-product"
PROD_WRITE="oauth-client-credentials-write-product"
LEGACY_PROD="oauth-client-credentials-product"
APP_NAME_READ_SCOPE="oauth-client-credentials-read-app"
APP_NAME_WRITE_SCOPE="oauth-client-credentials-write-app"
LEGACY_APP="oauth-client-credentials-app"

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
    for app_name in "$APP_NAME_READ_SCOPE" "$APP_NAME_WRITE_SCOPE" "$LEGACY_APP"; do
      EXISTING=$(apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
      if printf '%s' "$EXISTING" | jq -e --arg a "$app_name" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
        echo "Deleting developer app $app_name..."
        apigeecli apps delete --id "$DEVELOPER_ID" --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
      fi
    done
  fi
  echo "Deleting developer $DEV_EMAIL..."
  apigeecli developers delete --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
else
  echo "Developer $DEV_EMAIL does not exist."
fi

for prod_name in "$PROD_READ" "$PROD_WRITE" "$LEGACY_PROD"; do
  if apigeecli products get --name "$prod_name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Deleting API product $prod_name..."
    apigeecli products delete --name "$prod_name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null
  else
    echo "API product $prod_name does not exist."
  fi
done

if gcloud apigee apis describe "$PROXY_NAME" --organization="$PROJECT" >/dev/null 2>&1; then
  echo "Checking active deployments for $PROXY_NAME..."
  DEPLOYMENTS=$(gcloud apigee deployments list \
    --api="$PROXY_NAME" \
    --organization="$PROJECT" \
    --format="csv[no-heading](environment,revision)" 2>/dev/null || true)
  if [ -n "$DEPLOYMENTS" ]; then
    while IFS=, read -r env rev; do
      if [ -n "$env" ] && [ -n "$rev" ]; then
        echo "Undeploying $PROXY_NAME revision $rev from environment $env..."
        gcloud apigee apis undeploy "$rev" \
          --api="$PROXY_NAME" \
          --environment="$env" \
          --organization="$PROJECT"
      fi
    done <<<"$DEPLOYMENTS"
  fi
  echo "Deleting proxy $PROXY_NAME..."
  gcloud apigee apis delete "$PROXY_NAME" --organization="$PROJECT" --quiet
else
  echo "Proxy $PROXY_NAME does not exist."
fi

echo "Cleanup complete!"
