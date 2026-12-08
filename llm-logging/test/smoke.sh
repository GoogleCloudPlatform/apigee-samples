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

for var in APIGEE_PROJECT PROJECT_P1 REGION_P1 APIGEE_HOST; do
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

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

MODEL="${MODEL_ID:-gemini-2.5-flash}"
BASE_URL="https://${APIGEE_HOST%/}/v1/samples/llm-logging"
ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_P1}/locations/${REGION_P1}/publishers/google/models/${MODEL}:generateContent"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running llm-logging smoke tests against $ENDPOINT"

# 1. Invalid model ID path segment must be rejected with HTTP 400 and security headers.
HEADERS_FILE="$TMP_DIR/model.headers"
BODY_FILE="$TMP_DIR/model.body"
BAD_ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_P1}/locations/${REGION_P1}/publishers/google/models/INVALID_MODEL_NO_ACTION"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  --data '{"contents":[{"role":"user","parts":[{"text":"hello"}]}]}' \
  "$BAD_ENDPOINT")
if [ "$CODE" != "400" ]; then
  echo "FAIL [model-guard]: expected HTTP 400, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^x-content-type-options:.*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [model-guard]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [model-guard]: HTTP 400 with sanitized security headers"

# 2. Live Vertex AI request with a unique marker to correlate Cloud Logging entries.
MARKER="llm-logging-smoke-$(date +%s)-$$"
PAYLOAD_FILE="$TMP_DIR/request.json"
BODY_FILE="$TMP_DIR/response.json"
jq -n --arg marker "$MARKER" '{
  contents: [{role: "user", parts: [{text: ("Reply with the exact token " + $marker + " and one short sentence.")}]}],
  generationConfig: {
    maxOutputTokens: 64,
    temperature: 0.1,
    thinkingConfig: {thinkingBudget: 0}
  }
}' >"$PAYLOAD_FILE"

CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  --data @"$PAYLOAD_FILE" \
  "$ENDPOINT")
if [ "$CODE" != "200" ]; then
  echo "FAIL [generate-content]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.candidates[0].content.parts[0].text | type == "string" and length > 0' "$BODY_FILE" >/dev/null; then
  echo "FAIL [generate-content]: response missing generated text" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [generate-content]: HTTP 200 (marker: $MARKER)"

# 3. Verify both prompt and candidate structured JSON logs arrived in Cloud Logging for the same messageid.
PROMPT_FILTER="logName=\"projects/${APIGEE_PROJECT}/logs/apigee\" AND jsonPayload.proxyName=\"llm-logging-v1\" AND jsonPayload.llmLogType=\"prompt\" AND jsonPayload.content:\"${MARKER}\""
MSG_ID=""
PROMPT_FOUND=false
CANDIDATE_FOUND=false
for _ in $(seq 1 12); do
  if [ -z "$MSG_ID" ]; then
    PROMPT_LOGS=$(gcloud logging read "$PROMPT_FILTER" \
      --project="$APIGEE_PROJECT" \
      --freshness=5m \
      --limit=5 \
      --format="json" 2>/dev/null || echo "[]")
    MSG_ID=$(jq -r 'first(.[] | .jsonPayload.messageid | select(type == "string" and length > 0)) // empty' <<<"$PROMPT_LOGS")
  fi
  if [ -n "$MSG_ID" ]; then
    PROMPT_FOUND=true
    CORR_FILTER="logName=\"projects/${APIGEE_PROJECT}/logs/apigee\" AND jsonPayload.proxyName=\"llm-logging-v1\" AND jsonPayload.messageid=\"${MSG_ID}\""
    CORR_LOGS=$(gcloud logging read "$CORR_FILTER" \
      --project="$APIGEE_PROJECT" \
      --freshness=5m \
      --limit=10 \
      --format="json" 2>/dev/null || echo "[]")
    if jq -e 'any(.[]; .jsonPayload.llmLogType == "candidate" and (.jsonPayload.content | type == "string" and length > 0))' <<<"$CORR_LOGS" >/dev/null 2>&1; then
      CANDIDATE_FOUND=true
      break
    fi
  fi
  sleep 5
done

if [ "$PROMPT_FOUND" != "true" ] || [ "$CANDIDATE_FOUND" != "true" ]; then
  echo "FAIL [cloud-logging]: expected both prompt ($PROMPT_FOUND) and candidate ($CANDIDATE_FOUND) log entries for $MARKER (messageid: ${MSG_ID:-none})" >&2
  exit 1
fi
echo "PASS [cloud-logging]: verified prompt and candidate structured JSON logs (messageid: $MSG_ID) in projects/${APIGEE_PROJECT}/logs/apigee"

echo "All llm-logging smoke tests passed!"
