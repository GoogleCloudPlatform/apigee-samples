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
  curl -fsSL https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="distributed-tracing-opentelemetry"
PRODUCT_NAME="distributed-tracing-opentelemetry-product"
DEV_EMAIL="distributed-tracing-dev@example.com"
APP_NAME="distributed-tracing-app"
ENV_RATE="${ENV_TRACE_SAMPLING_RATE:-0.05}"
PROXY_RATE="${PROXY_TRACE_SAMPLING_RATE:-0.5}"
APIGEE_ENV_URL="https://apigee.googleapis.com/v1/organizations/$PROJECT/environments/$APIGEE_ENV"

gcloud config set project "$PROJECT"

echo "Checking Cloud Trace and Telemetry APIs on project $PROJECT..."
for api_name in cloudtrace.googleapis.com telemetry.googleapis.com; do
  if ! gcloud services list --enabled --project="$PROJECT" --filter="config.name=$api_name" --format="value(config.name)" | grep -qx "$api_name"; then
    echo "Enabling $api_name..."
    gcloud services enable "$api_name" --project="$PROJECT"
  fi
done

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

echo "Configuring OpenTelemetry Cloud Trace (OTLP + OTEL semantics) on environment $APIGEE_ENV (baseline rate: $ENV_RATE)..."
TRACE_CFG_PAYLOAD=$(jq -n \
  --arg endpoint "$PROJECT" \
  --argjson rate "$ENV_RATE" \
  '{
    exporter: "OPEN_TELEMETRY_CLOUD_TRACE",
    endpoint: $endpoint,
    traceProtocol: "OTLP",
    spanSemantics: "OTEL",
    samplingConfig: {
      sampler: "PROBABILITY",
      samplingRate: $rate
    }
  }')
curl -fsS -X PATCH \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d "$TRACE_CFG_PAYLOAD" \
  "${APIGEE_ENV_URL}/traceConfig" >/dev/null

echo "Configuring per-proxy trace sampling override for $PROXY_NAME (rate: $PROXY_RATE)..."
EXISTING_OVERRIDE_NAME=$(curl -fsS \
  -H "Authorization: Bearer $TOKEN" \
  "${APIGEE_ENV_URL}/traceConfig/overrides" |
  jq -r --arg proxy "$PROXY_NAME" 'first(.traceConfigOverrides[]? | select(.apiProxy == $proxy)) | if type == "object" then .name // empty else empty end')

OVERRIDE_PAYLOAD=$(jq -n \
  --arg proxy "$PROXY_NAME" \
  --argjson rate "$PROXY_RATE" \
  '{
    apiProxy: $proxy,
    samplingConfig: {
      sampler: "PROBABILITY",
      samplingRate: $rate
    }
  }')

if [ -n "$EXISTING_OVERRIDE_NAME" ]; then
  OVERRIDE_ID="${EXISTING_OVERRIDE_NAME##*/}"
  curl -fsS -X PATCH \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$OVERRIDE_PAYLOAD" \
    "${APIGEE_ENV_URL}/traceConfig/overrides/${OVERRIDE_ID}" >/dev/null
else
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$OVERRIDE_PAYLOAD" \
    "${APIGEE_ENV_URL}/traceConfig/overrides" >/dev/null
fi

echo "Ensuring API Product $PRODUCT_NAME exists..."
if apigeecli products get -n "$PRODUCT_NAME" -o "$PROJECT" -t "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "API Product $PRODUCT_NAME already exists."
else
  apigeecli products create \
    --name "$PRODUCT_NAME" \
    --display-name "$PRODUCT_NAME" \
    --proxies "$PROXY_NAME" \
    --envs "$APIGEE_ENV" \
    --approval auto \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

echo "Ensuring Developer $DEV_EMAIL exists..."
if apigeecli developers get -n "$DEV_EMAIL" -o "$PROJECT" -t "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Developer $DEV_EMAIL already exists."
else
  apigeecli developers create \
    --user "distributed-tracing-dev" \
    --email "$DEV_EMAIL" \
    --first "Distributed Tracing" \
    --last "Sample" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

echo "Ensuring Developer App $APP_NAME exists..."
if apigeecli apps get -n "$APP_NAME" -o "$PROJECT" -t "$TOKEN" --disable-check 2>/dev/null | jq -e --arg a "$APP_NAME" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
  echo "App $APP_NAME already exists."
else
  apigeecli apps create \
    --name "$APP_NAME" \
    --email "$DEV_EMAIL" \
    --prods "$PRODUCT_NAME" \
    --callback "https://example.com/callback" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

APIKEY=$(apigeecli apps get -n "$APP_NAME" -o "$PROJECT" -t "$TOKEN" --disable-check 2>/dev/null | jq -r 'if type == "array" then first(.[0].credentials[]?.consumerKey) // empty else empty end')
if [ -z "$APIKEY" ]; then
  echo "Failed to retrieve API key for $APP_NAME." >&2
  exit 1
fi

export APIKEY
echo "Waiting briefly for runtime trace config propagation..."
sleep 5

echo "Running verification tests..."
"$SCRIPT_DIR/test/smoke.sh"

echo ""
echo "Deployment complete!"
echo "  Proxy URL:            https://${APIGEE_HOST%/}/v1/samples/${PROXY_NAME}/echo"
echo "  API Key:              $APIKEY"
echo "  Apigee Debug UI:      https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT}"
echo "  Apigee Develop UI:    https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/develop/${REV}?project=${PROJECT}"
echo "  Cloud Trace Explorer: https://console.cloud.google.com/traces/explorer?project=${PROJECT}"
