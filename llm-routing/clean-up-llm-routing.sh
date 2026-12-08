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

for var in PROJECT_ID APIGEE_ENV SERVICE_ACCOUNT_NAME; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud jq curl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

export PATH="$PATH:$HOME/.apigeecli/bin"
if ! command -v apigeecli >/dev/null 2>&1; then
  echo "Installing apigeecli..."
  curl -fsS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  export PATH="$PATH:$HOME/.apigeecli/bin"
fi

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

VERTEXAI_PROJECT_ID="${VERTEXAI_PROJECT_ID:-$PROJECT_ID}"
PROXY_NAME="llm-routing-v1"
PRODUCT_NAME="llm-routing-product"
DEV_MONIKER="llm-routing-developer"
APP_NAME="llm-routing-app"
DEV_EMAIL="${DEV_MONIKER}@acme.com"
KVM_NAME="llm-routing-v1-modelprovider-config"
SA_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"

gcloud config set project "$PROJECT_ID"

echo "Checking App $APP_NAME..."
DEV_ID=$(apigeecli apps get -n "$APP_NAME" -o "$PROJECT_ID" --token "$TOKEN" --disable-check 2>/dev/null \
  | jq -r --arg app "$APP_NAME" 'if type == "array" then (first(.[] | select(.name == $app) | .developerId) // empty) else empty end' || true)
if [ -n "$DEV_ID" ]; then
  echo "Deleting App $APP_NAME..."
  apigeecli apps delete --id "$DEV_ID" --name "$APP_NAME" --org "$PROJECT_ID" --token "$TOKEN" --disable-check
else
  echo "App $APP_NAME does not exist."
fi

echo "Checking Developer $DEV_EMAIL..."
if apigeecli developers get -n "$DEV_EMAIL" -o "$PROJECT_ID" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Deleting Developer $DEV_EMAIL..."
  apigeecli developers delete --email "$DEV_EMAIL" --org "$PROJECT_ID" --token "$TOKEN" --disable-check
else
  echo "Developer $DEV_EMAIL does not exist."
fi

echo "Checking API Product $PRODUCT_NAME..."
if apigeecli products get -n "$PRODUCT_NAME" -o "$PROJECT_ID" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Deleting API Product $PRODUCT_NAME..."
  apigeecli products delete --name "$PRODUCT_NAME" --org "$PROJECT_ID" --token "$TOKEN" --disable-check
else
  echo "API Product $PRODUCT_NAME does not exist."
fi

echo "Checking KVM $KVM_NAME..."
if apigeecli kvms list -e "$APIGEE_ENV" -o "$PROJECT_ID" --token "$TOKEN" --disable-check \
  | jq -e --arg kvm "$KVM_NAME" 'type == "array" and any(.[]; . == $kvm)' >/dev/null 2>&1; then
  echo "Deleting KVM $KVM_NAME..."
  apigeecli kvms delete -e "$APIGEE_ENV" -n "$KVM_NAME" -o "$PROJECT_ID" --token "$TOKEN" --disable-check
else
  echo "KVM $KVM_NAME does not exist."
fi

if gcloud apigee apis describe "$PROXY_NAME" --organization="$PROJECT_ID" >/dev/null 2>&1; then
  echo "Checking active deployments for $PROXY_NAME..."
  DEPLOYMENTS=$(gcloud apigee deployments list \
    --api="$PROXY_NAME" \
    --organization="$PROJECT_ID" \
    --format="csv[no-heading](environment,revision)" 2>/dev/null || true)
  if [ -n "$DEPLOYMENTS" ]; then
    while IFS=, read -r env rev; do
      if [ -n "$env" ] && [ -n "$rev" ]; then
        echo "Undeploying $PROXY_NAME revision $rev from environment $env..."
        gcloud apigee apis undeploy "$rev" \
          --api="$PROXY_NAME" \
          --environment="$env" \
          --organization="$PROJECT_ID"
      fi
    done <<<"$DEPLOYMENTS"
  fi
  echo "Deleting proxy $PROXY_NAME..."
  gcloud apigee apis delete "$PROXY_NAME" --organization="$PROJECT_ID" --quiet
else
  echo "Proxy $PROXY_NAME does not exist."
fi

echo "Removing IAM bindings and service account $SA_EMAIL..."
for role in roles/logging.logWriter roles/iam.serviceAccountUser; do
  gcloud projects remove-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="$role" \
    --condition=None \
    --quiet >/dev/null 2>&1 || true
done

gcloud projects remove-iam-policy-binding "$VERTEXAI_PROJECT_ID" \
  --member="serviceAccount:${SA_EMAIL}" \
  --role="roles/aiplatform.user" \
  --condition=None \
  --quiet >/dev/null 2>&1 || true

if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT_ID" >/dev/null 2>&1; then
  gcloud iam service-accounts delete "$SA_EMAIL" --project="$PROJECT_ID" --quiet
else
  echo "Service account $SA_EMAIL does not exist."
fi

echo "Cleanup complete!"
