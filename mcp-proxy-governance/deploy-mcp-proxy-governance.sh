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
  val="${!var:-}"
  if [ -z "$val" ] || [[ "$val" == \<*\> ]]; then
    echo "Variable $var is not set (edit env.sh and replace placeholders first)." >&2
    exit 1
  fi
done

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

export PATH="$PATH:$HOME/.apigeecli/bin"
if ! command -v apigeecli >/dev/null 2>&1; then
  echo "Installing apigeecli..."
  curl -sS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="mcp-proxy-governance"
BASIC_PRODUCT="mcp-governance-basic-product"
ADMIN_PRODUCT="mcp-governance-admin-product"
DEV_EMAIL="mcp-governance-dev@example.com"
BASIC_APP="mcp-governance-basic-app"
ADMIN_APP="mcp-governance-admin-app"

gcloud config set project "$PROJECT"

echo "Importing Apigee proxy $PROXY_NAME from feature template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --from-template="$SCRIPT_DIR/template.yaml" \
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
  elif [ "$STATE" = "ERROR" ] || [ "$STATE" = "FAILED" ]; then
    echo "Deployment of $PROXY_NAME revision $REV failed with state: $STATE" >&2
    exit 1
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV deployment to become READY (last state: ${STATE:-unknown})." >&2
  exit 1
fi

upsert_mcp_product() {
  local name="$1"
  local payload="$2"
  local status
  status=$(curl -sS -o /dev/null -w "%{http_code}" \
    -H "Authorization: Bearer $TOKEN" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT/apiproducts/$name")
  if [ "$status" = "200" ]; then
    echo "Updating API Product $name..."
    curl -fsS -X PUT \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "$payload" \
      "https://apigee.googleapis.com/v1/organizations/$PROJECT/apiproducts/$name" >/dev/null
  else
    echo "Creating API Product $name..."
    curl -fsS -X POST \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "$payload" \
      "https://apigee.googleapis.com/v1/organizations/$PROJECT/apiproducts" >/dev/null
  fi
}

BASIC_PAYLOAD=$(cat <<EOF
{
  "name": "$BASIC_PRODUCT",
  "displayName": "MCP Governance Basic Product",
  "description": "Allows tools/list, get_weather (10/min), and get_stock_price (2/min). Excludes admin_reset.",
  "approvalType": "auto",
  "environments": ["$APIGEE_ENV"],
  "payloadOperationGroup": {
    "operationConfigs": [
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "tools/list" }
        ],
        "quota": { "limit": "100", "interval": "1", "timeUnit": "minute" }
      },
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "tools/call/get_weather" }
        ],
        "quota": { "limit": "10", "interval": "1", "timeUnit": "minute" }
      },
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "tools/call/get_stock_price" }
        ],
        "quota": { "limit": "2", "interval": "1", "timeUnit": "minute" }
      },
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "server/discover" }
        ],
        "quota": { "limit": "100", "interval": "1", "timeUnit": "minute" }
      }
    ]
  }
}
EOF
)

ADMIN_PAYLOAD=$(cat <<EOF
{
  "name": "$ADMIN_PRODUCT",
  "displayName": "MCP Governance Admin Product",
  "description": "Allows tools/list, server/discover, and all three tools including admin_reset.",
  "approvalType": "auto",
  "environments": ["$APIGEE_ENV"],
  "payloadOperationGroup": {
    "operationConfigs": [
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "tools/list" }
        ],
        "quota": { "limit": "100", "interval": "1", "timeUnit": "minute" }
      },
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "server/discover" }
        ],
        "quota": { "limit": "100", "interval": "1", "timeUnit": "minute" }
      },
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "tools/call/get_weather" }
        ],
        "quota": { "limit": "100", "interval": "1", "timeUnit": "minute" }
      },
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "tools/call/get_stock_price" }
        ],
        "quota": { "limit": "100", "interval": "1", "timeUnit": "minute" }
      },
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          { "operation": "tools/call/admin_reset" }
        ],
        "quota": { "limit": "100", "interval": "1", "timeUnit": "minute" }
      }
    ]
  }
}
EOF
)

upsert_mcp_product "$BASIC_PRODUCT" "$BASIC_PAYLOAD"
upsert_mcp_product "$ADMIN_PRODUCT" "$ADMIN_PAYLOAD"

echo "Ensuring Developer $DEV_EMAIL exists..."
if ! apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  apigeecli developers create \
    --user "mcp-governance-dev" \
    --email "$DEV_EMAIL" \
    --first "MCP" \
    --last "Developer" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check
fi

ensure_app_key() {
  local app_name="$1"
  local product_name="$2"
  local app_json
  app_json=$(apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || true)
  if [ "$(echo "$app_json" | jq -r 'type' 2>/dev/null || echo 'invalid')" != "array" ]; then
    apigeecli apps create \
      --name "$app_name" \
      --email "$DEV_EMAIL" \
      --prods "$product_name" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
    app_json=$(apigeecli apps get --name "$app_name" --org "$PROJECT" --token "$TOKEN" --disable-check)
  fi
  echo "$app_json" | jq -r 'if type == "array" then first(.[0].credentials[]?.consumerKey) // empty else empty end'
}

BASIC_KEY=$(ensure_app_key "$BASIC_APP" "$BASIC_PRODUCT")
ADMIN_KEY=$(ensure_app_key "$ADMIN_APP" "$ADMIN_PRODUCT")
if [ -z "$BASIC_KEY" ] || [ -z "$ADMIN_KEY" ]; then
  echo "Failed to retrieve API keys for $BASIC_APP / $ADMIN_APP." >&2
  exit 1
fi

echo ""
echo "Deployment complete."
echo "Endpoint: https://$APIGEE_HOST/v1/samples/mcp-proxy-governance"
echo "Inspect proxy: https://console.cloud.google.com/apigee/proxies/$PROXY_NAME/develop/$REV?project=$PROJECT"
echo "Debug session: https://console.cloud.google.com/apigee/proxies/$PROXY_NAME/debug?project=$PROJECT"
echo ""
echo "Running verification tests..."
BASIC_API_KEY="$BASIC_KEY" ADMIN_API_KEY="$ADMIN_KEY" "$SCRIPT_DIR/test/smoke.sh"
