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

for var in PROJECT APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud curl jq awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/cloud-logging"
TRACE_ID="smoke-$(date +%s)-$$"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

header_value() {
  local file="$1"
  local name="$2"
  awk -F: -v key="$name" '
    { sub(/\r$/, "") }
    tolower($1) == tolower(key) {
      val = substr($0, index($0, ":") + 1)
      sub(/^[[:space:]]+/, "", val)
      sub(/[[:space:]]+$/, "", val)
      print val
      exit
    }
  ' "$file"
}

echo "1. Testing proxy response and apiproxy revision header..."
STATUS=$(curl -sS -D "$TMP_DIR/headers" -o "$TMP_DIR/body" -w "%{http_code}" \
  -H "x-trace-id: $TRACE_ID" \
  "$BASE_URL")
if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200 from $BASE_URL, got $STATUS" >&2
  cat "$TMP_DIR/body" >&2
  exit 1
fi

if ! jq -e '.firstName == "John"' "$TMP_DIR/body" >/dev/null; then
  echo "Unexpected JSON payload from $BASE_URL:" >&2
  cat "$TMP_DIR/body" >&2
  exit 1
fi

PROXY_HDR=$(header_value "$TMP_DIR/headers" "apiproxy")
if [[ "$PROXY_HDR" != sample-cloud-logging\ r* ]]; then
  echo "Unexpected apiproxy header: '$PROXY_HDR'" >&2
  cat "$TMP_DIR/headers" >&2
  exit 1
fi

echo "2. Verifying asynchronous PostClientFlow entry in Cloud Logging (trace_id=$TRACE_ID)..."
LOG_FILTER="logName=\"projects/${PROJECT}/logs/apigee\" AND jsonPayload.trace_id=\"${TRACE_ID}\""
FOUND=false
attempts=0
while ((attempts < 18)); do
  LOGS=$(gcloud logging read "$LOG_FILTER" --project="$PROJECT" --limit=1 --format=json 2>/dev/null || echo "[]")
  if printf '%s' "$LOGS" | jq -e --arg tid "$TRACE_ID" 'length > 0 and .[0].jsonPayload.proxy == "sample-cloud-logging" and .[0].jsonPayload.trace_id == $tid' >/dev/null 2>&1; then
    FOUND=true
    break
  fi
  sleep 5
  # Re-send a request in case IAM roles/logging.logWriter was still propagating on attempt 1.
  if ((attempts % 3 == 2)); then
    curl -sS -o /dev/null -H "x-trace-id: $TRACE_ID" "$BASE_URL" || true
  fi
  attempts=$((attempts + 1))
done

if [ "$FOUND" != "true" ]; then
  echo "Timed out waiting for Cloud Logging entry matching: $LOG_FILTER" >&2
  exit 1
fi

echo "All cloud-logging smoke tests passed."
