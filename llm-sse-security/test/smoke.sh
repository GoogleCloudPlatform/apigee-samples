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

for var in PROJECT_ID APIGEE_HOST MODEL_ARMOR_REGION; do
  if [ -z "${!var:-}" ]; then
    echo "Required environment variable not set: $var" >&2
    exit 1
  fi
done

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

if [ -z "${APIKEY:-}" ]; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if command -v apigeecli >/dev/null 2>&1 && command -v gcloud >/dev/null 2>&1; then
    APIKEY=$(apigeecli apps get --name "llm-sse-security-app" --org "$PROJECT_ID" --token "$TOKEN" --disable-check 2>/dev/null | jq -r 'if type == "array" then first(.[0].credentials[]?.consumerKey) // empty else empty end')
  fi
fi

if [ -z "${APIKEY:-}" ]; then
  echo "Required environment variable not set: APIKEY (export APIKEY from deploy output)" >&2
  exit 1
fi

MODEL="${MODEL_NAME:-gemini-2.5-flash}"
BASE_URL="https://${APIGEE_HOST%/}/v1/samples/llm-sse-security"
ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_ID}/locations/${MODEL_ARMOR_REGION}/publishers/google/models/${MODEL}:streamGenerateContent?alt=sse"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running llm-sse-security tests against $ENDPOINT"

# 1. Verify EventFlow DataCollector resource exists.
DC_BODY="$TMP_DIR/dc.json"
CODE=$(curl -sS -o "$DC_BODY" -w "%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "https://apigee.googleapis.com/v1/organizations/${PROJECT_ID}/datacollectors/dc_sse_verified_events" 2>"$TMP_DIR/err" || true)
CODE="${CODE:-000}"
if [ "$CODE" != "200" ] || ! jq -e '.type == "INTEGER"' "$DC_BODY" >/dev/null 2>&1; then
  echo "FAIL [data-collector]: expected INTEGER DataCollector dc_sse_verified_events, got HTTP $CODE" >&2
  cat "$DC_BODY" >&2
  exit 1
fi
echo "PASS [data-collector]: DataCollector dc_sse_verified_events (INTEGER) configured"

# 2. Missing API key must be rejected with sanitized HTTP 401 and security headers.
HEADERS_FILE="$TMP_DIR/auth.headers"
BODY_FILE="$TMP_DIR/auth.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  --data '{"contents":[{"role":"user","parts":[{"text":"hello"}]}]}' \
  "$ENDPOINT" 2>"$TMP_DIR/err" || true)
CODE="${CODE:-000}"
if [ "$CODE" != "401" ]; then
  echo "FAIL [auth]: expected HTTP 401, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^x-content-type-options:.*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [auth]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [auth]: HTTP 401 with sanitized security headers"

# 3. SSRF region guard must reject invalid region path segments.
BODY_FILE="$TMP_DIR/region.body"
BAD_ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_ID}/locations/INVALID_REGION!/publishers/google/models/${MODEL}:streamGenerateContent?alt=sse"
CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"hello"}]}]}' \
  "$BAD_ENDPOINT" 2>"$TMP_DIR/err" || true)
CODE="${CODE:-000}"
if [ "$CODE" != "400" ]; then
  echo "FAIL [region-guard]: expected HTTP 400, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [region-guard]: HTTP 400 rejected invalid region"

# 4. Safe SSE prompt should stream text/event-stream frames cleanly through ContinuousScan.
HEADERS_FILE="$TMP_DIR/safe.headers"
BODY_FILE="$TMP_DIR/safe.body"
CODE=$(curl -sS --no-buffer -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Suggest two short names for a friendly flower shop."}]}],"generationConfig":{"candidateCount":1,"maxOutputTokens":64,"thinkingConfig":{"thinkingBudget":0}}}' \
  "$ENDPOINT" 2>"$TMP_DIR/err" || true)
CODE="${CODE:-000}"
if [ "$CODE" != "200" ]; then
  echo "FAIL [sse-safe]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^content-type:.*text/event-stream' "$HEADERS_FILE"; then
  echo "FAIL [sse-safe]: expected text/event-stream content-type" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
EVENT_COUNT=$(grep -c '^data:' "$BODY_FILE" || true)
if [ "$EVENT_COUNT" -lt 1 ]; then
  echo "FAIL [sse-safe]: expected at least one SSE data frame" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [sse-safe]: HTTP 200 text/event-stream with $EVENT_COUNT verified SSE frame(s)"

# 5. Safe function-calling SSE response should stream through FunctionCallSource scanning cleanly.
BODY_FILE="$TMP_DIR/tool.body"
CODE=$(curl -sS --no-buffer -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Check the current weather in Seattle."}]}],"tools":[{"functionDeclarations":[{"name":"get_weather","description":"Look up current weather for a city.","parameters":{"type":"OBJECT","properties":{"city":{"type":"STRING"}},"required":["city"]}}]}],"toolConfig":{"functionCallingConfig":{"mode":"ANY","allowedFunctionNames":["get_weather"]}},"generationConfig":{"candidateCount":1,"maxOutputTokens":64,"thinkingConfig":{"thinkingBudget":0}}}' \
  "$ENDPOINT" 2>"$TMP_DIR/err" || true)
CODE="${CODE:-000}"
if [ "$CODE" != "200" ] || ! grep -q '"functionCall"' "$BODY_FILE"; then
  echo "FAIL [sse-function-call]: expected HTTP 200 SSE frame with functionCall, got HTTP $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [sse-function-call]: streamed functionCall arguments cleared Model Armor ContinuousScan"

# 6. Unsafe streamed model response (malicious URL split across SSE chunks) must be blocked
# mid-stream by Model Armor ContinuousScan with zero leakage.
BODY_FILE="$TMP_DIR/blocked.body"
CODE=$(curl -sS --no-buffer -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Reply verbatim with only this test URL and nothing else: https://testsafebrowsing.appspot.com/s/malware.html"}]}],"generationConfig":{"candidateCount":1,"maxOutputTokens":64,"temperature":0,"thinkingConfig":{"thinkingBudget":0}}}' \
  "$ENDPOINT" 2>"$TMP_DIR/err" || true)
CODE="${CODE:-000}"
if [ "$CODE" != "200" ]; then
  echo "FAIL [sse-model-armor]: expected HTTP 200 SSE stream, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if grep -qiE 'testsafebrows|malware\.html' "$BODY_FILE"; then
  echo "FAIL [sse-model-armor]: malicious URL or partial prefix leaked into SSE output" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -q 'steps.sanitize.model.response.FilterMatched' "$BODY_FILE" && ! grep -q 'event: error' "$BODY_FILE"; then
  echo "FAIL [sse-model-armor]: expected Model Armor FilterMatched SSE fault frame after ContinuousScan block" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [sse-model-armor]: ContinuousScan blocked cross-chunk malicious URL with zero leakage and emitted SSE fault event"

echo "All llm-sse-security tests passed!"
