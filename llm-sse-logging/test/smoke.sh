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

for var in PROJECT_ID REGION APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "Required environment variable not set: $var" >&2
    exit 1
  fi
done

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

MODEL="${MODEL:-gemini-2.5-flash}"
BASE_URL="https://${APIGEE_HOST%/}/v1/samples/llm-sse-logging"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running smoke tests against $BASE_URL"

# 1. Invalid region in path is rejected with HTTP 400 (prevents target host manipulation).
BAD_HEADERS="$TMP_DIR/bad_headers.txt"
BAD_BODY="$TMP_DIR/bad_body.txt"
BAD_CODE=$(curl -sS -D "$BAD_HEADERS" -o "$BAD_BODY" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  --data '{"contents":[{"role":"user","parts":[{"text":"hi"}]}]}' \
  "${BASE_URL}/v1/projects/${PROJECT_ID}/locations/evil.example.com%23/publishers/google/models/${MODEL}:streamGenerateContent?alt=sse")

if [ "$BAD_CODE" != "400" ]; then
  echo "FAIL [region-guard]: expected HTTP 400 for invalid region, got $BAD_CODE" >&2
  cat "$BAD_BODY" >&2
  exit 1
fi
jq -e '.error.code == 400 and .error.status == "INVALID_ARGUMENT"' "$BAD_BODY" >/dev/null
if ! grep -qi '^x-content-type-options:[[:space:]]*nosniff' "$BAD_HEADERS"; then
  echo "FAIL [region-guard]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$BAD_HEADERS" >&2
  exit 1
fi
echo "PASS [region-guard]: rejected invalid region with HTTP 400"

# 2. Valid SSE stream request returns HTTP 200 text/event-stream with candidate chunks.
MARKER="smoke-$(date +%s)-$$"
SSE_HEADERS="$TMP_DIR/sse_headers.txt"
SSE_BODY="$TMP_DIR/sse_body.txt"
PAYLOAD_FILE="$TMP_DIR/payload.json"

jq -n --arg marker "$MARKER" '{
  contents: [{
    role: "user",
    parts: [{
      text: ("Reply with one short sentence containing the exact word \"" + $marker + "\" and a quote like \"hello\".")
    }]
  }],
  generationConfig: {
    candidateCount: 1,
    maxOutputTokens: 128,
    temperature: 0.2,
    thinkingConfig: {thinkingBudget: 0}
  }
}' >"$PAYLOAD_FILE"

SSE_ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_ID}/locations/${REGION}/publishers/google/models/${MODEL}:streamGenerateContent?alt=sse"
SSE_CODE=$(curl -sS -N -D "$SSE_HEADERS" -o "$SSE_BODY" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  --data @"$PAYLOAD_FILE" \
  "$SSE_ENDPOINT")

if [ "$SSE_CODE" != "200" ]; then
  echo "FAIL [sse-stream]: expected HTTP 200, got $SSE_CODE" >&2
  cat "$SSE_BODY" >&2
  exit 1
fi
if ! grep -qi '^content-type:[[:space:]]*text/event-stream' "$SSE_HEADERS"; then
  echo "FAIL [sse-stream]: expected text/event-stream Content-Type" >&2
  cat "$SSE_HEADERS" >&2
  exit 1
fi
DATA_COUNT=$(grep -c '^data:' "$SSE_BODY" || true)
if [ "$DATA_COUNT" -lt 1 ]; then
  echo "FAIL [sse-stream]: expected at least one SSE data frame" >&2
  cat "$SSE_BODY" >&2
  exit 1
fi
echo "PASS [sse-stream]: HTTP 200 text/event-stream ($DATA_COUNT SSE data frame(s))"

# 3. Verify both sse-request and sse-response structured JSON logs arrived in Cloud Logging.
REQ_LOGGED=false
RESP_LOGGED=false
attempts=0
while ((attempts < 15)); do
  LOGS_JSON=$(gcloud logging read \
    "logName=\"projects/${PROJECT_ID}/logs/apigee\" AND jsonPayload.proxyName=\"llm-sse-logging\" AND jsonPayload.content:\"${MARKER}\"" \
    --project="$PROJECT_ID" \
    --freshness=5m \
    --limit=10 \
    --format=json 2>/dev/null || echo "[]")

  if echo "$LOGS_JSON" | jq -e 'any(.[]; .jsonPayload.llmLogType == "sse-request")' >/dev/null 2>&1; then
    REQ_LOGGED=true
  fi
  if echo "$LOGS_JSON" | jq -e 'any(.[]; .jsonPayload.llmLogType == "sse-response")' >/dev/null 2>&1; then
    RESP_LOGGED=true
  fi
  if [ "$REQ_LOGGED" = "true" ] && [ "$RESP_LOGGED" = "true" ]; then
    break
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$REQ_LOGGED" != "true" ] || [ "$RESP_LOGGED" != "true" ]; then
  echo "FAIL [cloud-logging]: missing structured Cloud Logging entries for marker=$MARKER (request=$REQ_LOGGED, response=$RESP_LOGGED)" >&2
  exit 1
fi
echo "PASS [cloud-logging]: verified both sse-request and sse-response structured JSON logs"

echo "All llm-sse-logging smoke tests passed!"
