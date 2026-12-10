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

for cmd in gcloud curl jq python3; do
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
PROXY_NAME="llm-proxy-mode-and-prompt-limits"
PRODUCT_NAME="llm-proxy-mode-product"
DEV_EMAIL="llm-proxy-mode-dev@example.com"
APP_NAME="llm-proxy-mode-app"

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

# Ensure <ProxyOperationMode defaultFormat="OPENAI_CHAT_COMPLETIONS">LLM</ProxyOperationMode>
# is set so request-path policy faults (VerifyAPIKey, PromptTokenLimit, LLMTokenQuota)
# are formatted as OpenAI Chat Completions error envelopes even without a live backend route.
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
curl -fsS -H "Authorization: Bearer $TOKEN" \
  "https://apigee.googleapis.com/v1/organizations/$PROJECT/apis/$PROXY_NAME/revisions/$REV?format=bundle" \
  -o "$TMP_DIR/imported.zip"

NEEDS_PATCH=$(python3 - "$TMP_DIR/imported.zip" "$TMP_DIR/patched.zip" "$PROXY_NAME" <<'PY'
import sys, zipfile
src, dst, proxy = sys.argv[1], sys.argv[2], sys.argv[3]
target_xml = f"apiproxy/{proxy}.xml"
patched = False
with zipfile.ZipFile(src, "r") as zin, zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        data = zin.read(item.filename)
        if item.filename == target_xml:
            text = data.decode("utf-8")
            if 'defaultFormat="OPENAI_CHAT_COMPLETIONS"' not in text:
                new_text = text.replace(
                    "<ProxyOperationMode>LLM</ProxyOperationMode>",
                    '<ProxyOperationMode defaultFormat="OPENAI_CHAT_COMPLETIONS">LLM</ProxyOperationMode>',
                )
                if new_text != text:
                    data = new_text.encode("utf-8")
                    patched = True
        zout.writestr(item, data)
print("true" if patched else "false")
PY
)

if [ "$NEEDS_PATCH" = "true" ]; then
  echo "Applying defaultFormat=OPENAI_CHAT_COMPLETIONS to ProxyOperationMode descriptor..."
  OLD_REV="$REV"
  REV=$(curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -F "file=@$TMP_DIR/patched.zip" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT/apis?name=$PROXY_NAME&action=import" \
    | jq -r '.revision')
  curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT/apis/$PROXY_NAME/revisions/$OLD_REV" >/dev/null 2>&1 || true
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

PRODUCT_PAYLOAD=$(cat <<EOF
{
  "name": "$PRODUCT_NAME",
  "displayName": "LLM Proxy Mode Product",
  "description": "Enforces 50 LLM tokens/minute per user on /v1/chat/completions.",
  "approvalType": "auto",
  "environments": ["$APIGEE_ENV"],
  "operationGroup": {
    "operationConfigType": "proxy",
    "operationConfigs": [
      {
        "apiSource": "$PROXY_NAME",
        "operations": [
          {
            "resource": "/v1/chat/completions",
            "methods": ["POST"]
          }
        ]
      }
    ]
  },
  "llmOperationGroup": {
    "operationConfigs": [
      {
        "apiSource": "$PROXY_NAME",
        "llmOperations": [
          {
            "resource": "/v1/chat/completions",
            "methods": ["POST"],
            "model": "gpt-4o-mini"
          }
        ],
        "llmTokenQuota": {
          "limit": "50",
          "interval": "1",
          "timeUnit": "minute"
        }
      }
    ]
  }
}
EOF
)

STATUS=$(curl -sS -o /dev/null -w "%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "https://apigee.googleapis.com/v1/organizations/$PROJECT/apiproducts/$PRODUCT_NAME")
if [ "$STATUS" = "200" ]; then
  echo "Updating API Product $PRODUCT_NAME..."
  curl -fsS -X PUT \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$PRODUCT_PAYLOAD" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT/apiproducts/$PRODUCT_NAME" >/dev/null
else
  echo "Creating API Product $PRODUCT_NAME..."
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$PRODUCT_PAYLOAD" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT/apiproducts" >/dev/null
fi

echo "Ensuring Developer $DEV_EMAIL exists..."
if ! apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  apigeecli developers create \
    --user "llm-proxy-mode-dev" \
    --email "$DEV_EMAIL" \
    --first "LLM" \
    --last "Developer" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check
fi

echo "Ensuring Developer App $APP_NAME exists..."
APP_JSON=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || true)
if [ "$(echo "$APP_JSON" | jq -r 'type' 2>/dev/null || echo 'invalid')" != "array" ]; then
  apigeecli apps create \
    --name "$APP_NAME" \
    --email "$DEV_EMAIL" \
    --prods "$PRODUCT_NAME" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
  APP_JSON=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check)
fi

API_KEY=$(echo "$APP_JSON" | jq -r 'if type == "array" then first(.[0].credentials[]?.consumerKey) // empty else empty end')
if [ -z "$API_KEY" ]; then
  echo "Failed to retrieve API key for $APP_NAME." >&2
  exit 1
fi

echo ""
echo "Deployment complete."
echo "Endpoint: https://$APIGEE_HOST/v1/samples/llm-proxy-mode/v1/chat/completions"
echo "Inspect proxy: https://console.cloud.google.com/apigee/proxies/$PROXY_NAME/develop/$REV?project=$PROJECT"
echo "Debug session: https://console.cloud.google.com/apigee/proxies/$PROXY_NAME/debug?project=$PROJECT"
echo ""
echo "Running verification tests..."
API_KEY="$API_KEY" "$SCRIPT_DIR/test/smoke.sh"
