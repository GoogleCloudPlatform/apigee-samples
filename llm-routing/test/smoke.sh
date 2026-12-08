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

for var in PROJECT_ID APIGEE_HOST; do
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

export PATH="$PATH:$HOME/.apigeecli/bin"
if [ -z "${APIKEY:-}" ]; then
  if [ -z "${TOKEN:-}" ]; then
    TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
  fi
  APIKEY=$(apigeecli apps get -n "llm-routing-app" -o "$PROJECT_ID" --token "$TOKEN" --disable-check \
    | jq -r 'if type == "array" then (.[0].credentials[0].consumerKey // empty) else empty end')
fi

if [ -z "$APIKEY" ] || [ "$APIKEY" = "null" ]; then
  echo "Unable to resolve APIKEY for llm-routing-app" >&2
  exit 1
fi

MODEL="${GEMINI_MODEL_ID:-gemini-2.5-flash}"
ENDPOINT="https://${APIGEE_HOST%/}/v1/samples/llm-routing/chat/completions"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running llm-routing smoke tests against $ENDPOINT"

# 1. Missing API key must be rejected with HTTP 401 and security headers.
HEADERS_FILE="$TMP_DIR/auth.headers"
BODY_FILE="$TMP_DIR/auth.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-llm-provider: google" \
  --data '{"model":"google/gemini-2.5-flash","messages":[{"role":"user","content":[{"type":"text","text":"hello"}]}]}' \
  "$ENDPOINT")
if [ "$CODE" != "401" ]; then
  echo "FAIL [auth-guard]: expected HTTP 401, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^x-content-type-options:.*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [auth-guard]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [auth-guard]: HTTP 401 with sanitized security headers"

# 2. Unsupported x-llm-provider must be rejected by OASValidation with HTTP 400.
HEADERS_FILE="$TMP_DIR/oas.headers"
BODY_FILE="$TMP_DIR/oas.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  -H "x-llm-provider: invalid-provider" \
  --data '{"model":"google/gemini-2.5-flash","messages":[{"role":"user","content":[{"type":"text","text":"hello"}]}]}' \
  "$ENDPOINT")
if [ "$CODE" != "400" ]; then
  echo "FAIL [oas-provider-guard]: expected HTTP 400, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^x-content-type-options:.*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [oas-provider-guard]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [oas-provider-guard]: HTTP 400 with sanitized security headers"

# 3. Unspecified query parameter must be rejected by OASValidation with HTTP 400.
BODY_FILE="$TMP_DIR/query.body"
CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  -H "x-llm-provider: google" \
  --data '{"model":"google/gemini-2.5-flash","messages":[{"role":"user","content":[{"type":"text","text":"hello"}]}]}' \
  "${ENDPOINT}?unexpected=1")
if [ "$CODE" != "400" ]; then
  echo "FAIL [oas-query-guard]: expected HTTP 400, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [oas-query-guard]: HTTP 400 on unspecified query parameter"

# 4. Live Google Vertex AI chat completion request with Cloud Logging enabled.
MARKER="llm-routing-smoke-$(date +%s)-$$"
PAYLOAD_FILE="$TMP_DIR/google.req.json"
BODY_FILE="$TMP_DIR/google.resp.json"
jq -n --arg model "google/${MODEL}" --arg marker "$MARKER" '{
  model: $model,
  messages: [{
    role: "user",
    content: [{type: "text", text: ("Reply with one short sentence containing " + $marker + ".")}]
  }],
  max_tokens: 64,
  stream: false
}' >"$PAYLOAD_FILE"

CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "x-apikey: $APIKEY" \
  -H "x-llm-provider: google" \
  -H "x-logpayload: true" \
  --data @"$PAYLOAD_FILE" \
  "$ENDPOINT")
if [ "$CODE" != "200" ]; then
  echo "FAIL [google-chat]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.choices[0].message.content | type == "string" and length > 0' "$BODY_FILE" >/dev/null; then
  echo "FAIL [google-chat]: response missing choices[0].message.content" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [google-chat]: HTTP 200 from Vertex AI OpenAI-compatible endpoint (marker: $MARKER)"

# 5. Verify structured JSON log entry reached Cloud Logging from PostClientFlow.
LOG_FILTER="logName=\"projects/${PROJECT_ID}/logs/llm-routing-v1\" AND jsonPayload.modelProvider=\"google\" AND jsonPayload.payload:\"${MARKER}\""
LOG_FOUND=false
for _ in $(seq 1 12); do
  LOGS=$(gcloud logging read "$LOG_FILTER" \
    --project="$PROJECT_ID" \
    --freshness=5m \
    --limit=5 \
    --format="json" 2>/dev/null || echo "[]")
  if jq -e 'length > 0' <<<"$LOGS" >/dev/null 2>&1; then
    LOG_FOUND=true
    break
  fi
  sleep 5
done

if [ "$LOG_FOUND" != "true" ]; then
  echo "FAIL [cloud-logging]: expected structured log entry for $MARKER in projects/${PROJECT_ID}/logs/llm-routing-v1" >&2
  exit 1
fi
echo "PASS [cloud-logging]: verified JSON-escaped payload log in projects/${PROJECT_ID}/logs/llm-routing-v1"

echo "All llm-routing smoke tests passed!"
