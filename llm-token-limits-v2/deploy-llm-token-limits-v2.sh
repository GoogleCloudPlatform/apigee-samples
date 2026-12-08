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

if [ -z "${REGION:-}" ]; then
  echo "No REGION variable set" >&2
  exit 1
fi

if [[ ! "$REGION" =~ ^[a-z0-9-]+$ ]]; then
  echo "Invalid REGION value: $REGION" >&2
  exit 1
fi

if [ -z "${APIGEE_ENV:-}" ]; then
  echo "No APIGEE_ENV variable set" >&2
  exit 1
fi

if [ -z "${APIGEE_HOST:-}" ]; then
  echo "No APIGEE_HOST variable set" >&2
  exit 1
fi

for cmd in gcloud curl jq awk; do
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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="llm-token-limits-v2"

gcloud config set project "$PROJECT"

echo "Deploying Apigee artifacts..."

echo "Ensuring Data Collectors exist..."
create_datacollector_if_missing() {
  local name="$1"
  local desc="$2"
  if apigeecli datacollectors get -n "$name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "Data collector $name already exists."
  else
    apigeecli datacollectors create -d "$desc" -n "$name" -p INTEGER --org "$PROJECT" --token "$TOKEN" --disable-check
  fi
}

create_datacollector_if_missing "dc_candidates_token_count_v2" "Candidates token count v2"
create_datacollector_if_missing "dc_prompt_token_count_v2" "Prompt token count v2"
create_datacollector_if_missing "dc_total_token_count_v2" "Total token count v2"

echo "Ensuring Token Consumption Report exists..."
EXISTING_REPORT=$(curl -fsS "https://apigee.googleapis.com/v1/organizations/$PROJECT/reports?expand=true" \
  --header "Authorization: Bearer $TOKEN" \
  --header 'Accept: application/json' \
  --compressed | jq -r 'first(.qualifier[]? | select(.displayName=="Tokens Consumption Report v2") | .name) // empty')

if [ -n "$EXISTING_REPORT" ]; then
  echo "Report Tokens Consumption Report v2 already exists ($EXISTING_REPORT)."
else
  curl -fsS --request POST \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT/reports" \
    --header "Authorization: Bearer $TOKEN" \
    --header 'Accept: application/json' \
    --header 'Content-Type: application/json' \
    --data '{"name":"tokens-consumption-report-v2","displayName":"Tokens Consumption Report v2","metrics":[{"name":"dc_prompt_token_count_v2","function":"sum"},{"name":"dc_candidates_token_count_v2","function":"sum"},{"name":"dc_total_token_count_v2","function":"sum"}],"dimensions":["api_product","developer_app"],"properties":[{"value":[{}]}],"chartType":"line"}' \
    --compressed >/dev/null
  echo "Created report Tokens Consumption Report v2."
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
cp -R "$SCRIPT_DIR/features" "$TMP_DIR/features"
awk -v region="$REGION" '{ sub(/\r$/, ""); if ($0 ~ /^[[:space:]]*default:[[:space:]]*us-central1[[:space:]]*$/) print "    default: " region; else print $0 }' \
  "$SCRIPT_DIR/template.yaml" >"$TMP_DIR/template.yaml"

echo "Importing Apigee proxy $PROXY_NAME from feature template (region=$REGION)..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --from-template="$TMP_DIR/template.yaml" \
  --organization="$PROJECT" \
  --format="value(revision)")

if [ -z "$REV" ]; then
  echo "Failed to import proxy $PROXY_NAME from template." >&2
  exit 1
fi

echo "Deploying $PROXY_NAME revision $REV to environment $APIGEE_ENV..."
gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to become READY..."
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
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV deployment to become READY (last state: ${STATE:-unknown})." >&2
  exit 1
fi

echo "Ensuring AI Products exist..."
cat >"$TMP_DIR/opgrp.json" <<EOF
{
  "operationConfigs": [
    {
      "apiSource": "$PROXY_NAME",
      "operations": [
        {
          "resource": "/",
          "methods": [
            "POST"
          ]
        }
      ]
    }
  ],
  "operationConfigType": "proxy"
}
EOF

create_product_if_missing() {
  local name="$1"
  local display_name="$2"
  local llmopgrp_file="$3"
  if apigeecli products get --name "$name" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
    echo "API Product $name already exists."
  else
    apigeecli products create \
      --name "$name" \
      --display-name "$display_name" \
      --envs "$APIGEE_ENV" \
      --scopes "READ" \
      --scopes "WRITE" \
      --scopes "ACTION" \
      --approval auto \
      --opgrp "$TMP_DIR/opgrp.json" \
      --llmopgrp "$llmopgrp_file" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check
  fi
}

create_product_if_missing "ai-product-bronze-v2" "AI Product Bronze v2" "$SCRIPT_DIR/aiproduct-bronze.json"
create_product_if_missing "ai-product-silver-v2" "AI Product Silver v2" "$SCRIPT_DIR/aiproduct-silver.json"

echo "Ensuring Developer exists..."
if apigeecli developers get --email aidev-v2@cymbal.com --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Developer aidev-v2@cymbal.com already exists."
else
  apigeecli developers create \
    --user testuser-v2 \
    --email aidev-v2@cymbal.com \
    --first Test \
    --last Userv2 \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check
fi

echo "Ensuring Developer App and credentials exist..."
APP_JSON=$(apigeecli apps get --name ai-consumer-app-v2 --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || true)
if [ "$(echo "$APP_JSON" | jq -r 'type' 2>/dev/null || echo 'invalid')" != "array" ]; then
  apigeecli apps create \
    --name ai-consumer-app-v2 \
    --email aidev-v2@cymbal.com \
    --prods ai-product-bronze-v2 \
    --callback https://developers.google.com/oauthplayground/ \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check
  APP_JSON=$(apigeecli apps get --name ai-consumer-app-v2 --org "$PROJECT" --token "$TOKEN" --disable-check)
fi

BRONZE_KEY=$(echo "$APP_JSON" | jq -r 'first(.[0].credentials[]? | select(.apiProducts[]?.apiproduct=="ai-product-bronze-v2") | .consumerKey) // empty')
if [ -z "$BRONZE_KEY" ]; then
  apigeecli apps genkey \
    --name ai-consumer-app-v2 \
    -d aidev-v2@cymbal.com \
    --prods ai-product-bronze-v2 \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check
  APP_JSON=$(apigeecli apps get --name ai-consumer-app-v2 --org "$PROJECT" --token "$TOKEN" --disable-check)
  BRONZE_KEY=$(echo "$APP_JSON" | jq -r 'first(.[0].credentials[]? | select(.apiProducts[]?.apiproduct=="ai-product-bronze-v2") | .consumerKey) // empty')
fi

SILVER_KEY=$(echo "$APP_JSON" | jq -r 'first(.[0].credentials[]? | select(.apiProducts[]?.apiproduct=="ai-product-silver-v2") | .consumerKey) // empty')
if [ -z "$SILVER_KEY" ]; then
  apigeecli apps genkey \
    --name ai-consumer-app-v2 \
    -d aidev-v2@cymbal.com \
    --prods ai-product-silver-v2 \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check
  APP_JSON=$(apigeecli apps get --name ai-consumer-app-v2 --org "$PROJECT" --token "$TOKEN" --disable-check)
  SILVER_KEY=$(echo "$APP_JSON" | jq -r 'first(.[0].credentials[]? | select(.apiProducts[]?.apiproduct=="ai-product-silver-v2") | .consumerKey) // empty')
fi

echo ""
echo "All the Apigee artifacts are successfully deployed!"
echo "You can now go back to the Colab notebook to test the sample. You will need the following keys and variables during your test."
echo "Your BRONZE API Key is: $BRONZE_KEY"
echo "Your SILVER API Key is: $SILVER_KEY"
echo ""
echo "Your PROJECT_ID is: $PROJECT"
echo "Your LOCATION is: $REGION"
echo "Your API_ENDPOINT is: https://$APIGEE_HOST/v2/samples/llm-token-limits"
echo ""
echo "To run the CLI smoke tests (note: this consumes Bronze quota for the current 5-minute window):"
echo "BRONZE_KEY=\"$BRONZE_KEY\" SILVER_KEY=\"$SILVER_KEY\" ./test/smoke.sh"
