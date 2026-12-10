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

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

export PATH="$PATH:$HOME/.apigeecli/bin"
if ! command -v apigeecli >/dev/null 2>&1; then
  echo "Installing apigeecli..."
  curl -fsSL https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
fi

PROXY_NAME="distributed-tracing-opentelemetry"
PRODUCT_NAME="distributed-tracing-opentelemetry-product"
DEV_EMAIL="distributed-tracing-dev@example.com"
APP_NAME="distributed-tracing-app"
APIGEE_ENV_URL="https://apigee.googleapis.com/v1/organizations/$PROJECT/environments/$APIGEE_ENV"

gcloud config set project "$PROJECT"

echo "Deleting Developer App $APP_NAME (if present)..."
DEV_ID=$(apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null | jq -r '.developerId // empty' || true)
if [ -n "$DEV_ID" ]; then
  apigeecli apps delete --id "$DEV_ID" --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1 || true
fi

echo "Deleting Developer $DEV_EMAIL (if present)..."
apigeecli developers delete --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1 || true

echo "Deleting API Product $PRODUCT_NAME (if present)..."
apigeecli products delete --name "$PRODUCT_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1 || true

echo "Removing per-proxy traceConfig override for $PROXY_NAME (if present)..."
OVERRIDE_NAMES=$(curl -sS \
  -H "Authorization: Bearer $TOKEN" \
  "${APIGEE_ENV_URL}/traceConfig/overrides" |
  jq -r --arg proxy "$PROXY_NAME" '.traceConfigOverrides // [] | map(select(.apiProxy == $proxy) | .name) | .[]' 2>/dev/null || true)
if [ -n "$OVERRIDE_NAMES" ]; then
  while IFS= read -r ov_name; do
    [ -z "$ov_name" ] && continue
    ov_id="${ov_name##*/}"
    curl -fsS -X DELETE \
      -H "Authorization: Bearer $TOKEN" \
      "${APIGEE_ENV_URL}/traceConfig/overrides/${ov_id}" >/dev/null 2>&1 || true
  done <<<"$OVERRIDE_NAMES"
fi

if [ "${KEEP_ENV_TRACE_CONFIG:-false}" != "true" ]; then
  echo "Setting environment $APIGEE_ENV traceConfig sampling to OFF (set KEEP_ENV_TRACE_CONFIG=true to keep enabled)..."
  OFF_PAYLOAD=$(jq -n --arg endpoint "$PROJECT" '{
    exporter: "OPEN_TELEMETRY_CLOUD_TRACE",
    endpoint: $endpoint,
    traceProtocol: "OTLP",
    spanSemantics: "OTEL",
    samplingConfig: {
      sampler: "OFF"
    }
  }')
  curl -fsS -X PATCH \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$OFF_PAYLOAD" \
    "${APIGEE_ENV_URL}/traceConfig" >/dev/null 2>&1 || true
fi

echo "Undeploying $PROXY_NAME from environment $APIGEE_ENV (if deployed)..."
DEPLOYED_REVS=$(gcloud apigee deployments list \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --format="value(revision)" 2>/dev/null || true)
if [ -n "$DEPLOYED_REVS" ]; then
  while IFS= read -r rev; do
    [ -z "$rev" ] && continue
    gcloud apigee apis undeploy "$rev" \
      --api="$PROXY_NAME" \
      --environment="$APIGEE_ENV" \
      --organization="$PROJECT" >/dev/null 2>&1 || true
  done <<<"$DEPLOYED_REVS"
fi

echo "Deleting proxy $PROXY_NAME (if present)..."
gcloud apigee apis delete "$PROXY_NAME" \
  --organization="$PROJECT" \
  --quiet >/dev/null 2>&1 || true

echo "Cleanup complete for $PROXY_NAME."
