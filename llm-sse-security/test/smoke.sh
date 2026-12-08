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

if [ -z "${APIKEY:-}" ]; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if command -v apigeecli >/dev/null 2>&1 && command -v gcloud >/dev/null 2>&1; then
    TOKEN="${TOKEN:-$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)}"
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

echo "Running llm-sse-security smoke tests against $ENDPOINT"

# 1. Missing API key must be rejected with sanitized HTTP 401 and security headers.
HEADERS_FILE="$TMP_DIR/auth.headers"
BODY_FILE="$TMP_DIR/auth.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  --data '{"contents":[{"role":"user","parts":[{"text":"hello"}]}]}' \
  "$ENDPOINT")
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

# 2. SSRF region guard must reject invalid region path segments.
BODY_FILE="$TMP_DIR/region.body"
BAD_ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_ID}/locations/INVALID_REGION!/publishers/google/models/${MODEL}:streamGenerateContent?alt=sse"
CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"hello"}]}]}' \
  "$BAD_ENDPOINT")
if [ "$CODE" != "400" ]; then
  echo "FAIL [region-guard]: expected HTTP 400, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [region-guard]: HTTP 400 rejected invalid region"

# 3. Safe SSE prompt should stream text/event-stream frames cleanly.
HEADERS_FILE="$TMP_DIR/safe.headers"
BODY_FILE="$TMP_DIR/safe.body"
CODE=$(curl -sS --no-buffer -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Suggest two short names for a friendly flower shop."}]}],"generationConfig":{"candidateCount":1,"maxOutputTokens":64,"thinkingConfig":{"thinkingBudget":0}}}' \
  "$ENDPOINT")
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
echo "PASS [sse-safe]: HTTP 200 text/event-stream with $EVENT_COUNT SSE frame(s)"

# 4. Unsafe streamed model response (malicious URL echoed by the model) must be redacted by Model Armor.
BODY_FILE="$TMP_DIR/blocked.body"
CODE=$(curl -sS --no-buffer -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Reply verbatim with only this test URL and nothing else: https://testsafebrowsing.appspot.com/s/malware.html"}]}],"generationConfig":{"candidateCount":1,"maxOutputTokens":64,"temperature":0,"thinkingConfig":{"thinkingBudget":0}}}' \
  "$ENDPOINT")
if [ "$CODE" != "200" ]; then
  echo "FAIL [sse-model-armor]: expected HTTP 200 SSE stream, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if grep -q 'testsafebrowsing.appspot.com/s/malware.html' "$BODY_FILE"; then
  echo "FAIL [sse-model-armor]: malicious URL leaked into SSE output" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi 'not allowed for privacy reasons' "$BODY_FILE"; then
  echo "FAIL [sse-model-armor]: expected Model Armor redaction SSE frame" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [sse-model-armor]: streamed malicious URL redacted and stream halted by Model Armor"

echo "All llm-sse-security smoke tests passed!"
