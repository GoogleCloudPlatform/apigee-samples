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

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

export PATH="$PATH:$HOME/.apigeecli/bin"
if ! command -v apigeecli >/dev/null 2>&1; then
  echo "Installing apigeecli..."
  curl -sS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
fi

PROXY_NAME="llm-token-limits-v2"

gcloud config set project "$PROJECT"

echo "Checking Developer and Developer App..."
DEVELOPER_ID=$(apigeecli developers get --email aidev-v2@cymbal.com --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null | jq -r '.developerId // empty' || true)
if [ -n "$DEVELOPER_ID" ]; then
  APP_JSON=$(apigeecli apps get --name ai-consumer-app-v2 --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || true)
  if [ "$(echo "$APP_JSON" | jq -r 'type' 2>/dev/null || echo 'invalid')" = "array" ]; then
    echo "Deleting Developer App ai-consumer-app-v2..."
    apigeecli apps delete --id "$DEVELOPER_ID" --name ai-consumer-app-v2 --org "$PROJECT" --token "$TOKEN" --disable-check
  fi
  echo "Deleting Developer aidev-v2@cymbal.com..."
  apigeecli developers delete --email aidev-v2@cymbal.com --org "$PROJECT" --token "$TOKEN" --disable-check
else
  echo "Developer aidev-v2@cymbal.com does not exist."
fi

for product in ai-product-bronze-v2 ai-product-silver-v2; do
  if apigeecli products get --name "$product" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Deleting API Product $product..."
    apigeecli products delete --name "$product" --org "$PROJECT" --token "$TOKEN" --disable-check
  else
    echo "API Product $product does not exist."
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
  gcloud apigee apis delete "$PROXY_NAME" \
    --organization="$PROJECT" \
    --quiet
else
  echo "Proxy $PROXY_NAME does not exist."
fi

echo "Checking Token Consumption v2 Report..."
REPORT_NAME=$(curl -sS "https://apigee.googleapis.com/v1/organizations/$PROJECT/reports?expand=true" \
  --header "Authorization: Bearer $TOKEN" \
  --header 'Accept: application/json' \
  --compressed | jq -r '.qualifier[]? | select(.displayName=="Tokens Consumption Report v2") | .name' | head -n 1 || true)

if [ -n "$REPORT_NAME" ]; then
  echo "Deleting report $REPORT_NAME..."
  curl -fsS --request DELETE \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT/reports/$REPORT_NAME" \
    --header "Authorization: Bearer $TOKEN" \
    --header 'Accept: application/json' \
    --compressed >/dev/null
else
  echo "Report Tokens Consumption Report v2 does not exist."
fi

for dc in dc_candidates_token_count_v2 dc_prompt_token_count_v2 dc_total_token_count_v2; do
  if apigeecli datacollectors get -n "$dc" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Deleting Data Collector $dc..."
    apigeecli datacollectors delete -n "$dc" --org "$PROJECT" --token "$TOKEN" --disable-check
  else
    echo "Data Collector $dc does not exist."
  fi
done

echo "Clean up complete!"
