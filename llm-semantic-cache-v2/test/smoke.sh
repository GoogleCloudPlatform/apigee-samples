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

for var in PROJECT REGION APIGEE_HOST; do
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
ENDPOINT="https://${APIGEE_HOST%/}/v2/samples/llm-semantic-cache/v1/projects/${PROJECT}/locations/${REGION}/publishers/google/models/${MODEL}:generateContent"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

send_prompt() {
  local prompt="$1"
  local payload_file="$TMP_DIR/payload.json"
  local body_file="$TMP_DIR/body.txt"

  jq -n --arg prompt "$prompt" '{
    contents: [{role: "user", parts: [{text: $prompt}]}],
    generationConfig: {
      maxOutputTokens: 128,
      temperature: 0.2,
      thinkingConfig: {thinkingBudget: 0}
    }
  }' >"$payload_file"

  RESULT=$(curl -sS -o "$body_file" -w "%{http_code} %{time_total}" \
    -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    --data @"$payload_file" \
    "$ENDPOINT")
  read -r HTTP_CODE TIME_TOTAL <<<"$RESULT"
  BODY_FILE="$body_file"
}

echo "Running semantic cache smoke tests against $ENDPOINT"

# 1. First request (cold miss) populates the semantic cache.
send_prompt "In one short sentence, why does the sky appear blue?"
if [ "$HTTP_CODE" != "200" ]; then
  echo "FAIL [cache-miss]: expected HTTP 200, got $HTTP_CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.candidates[0].content.parts[0].text | type == "string" and length > 0' "$BODY_FILE" >/dev/null; then
  echo "FAIL [cache-miss]: response missing generated text" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
FIRST_TIME="$TIME_TOTAL"
echo "PASS [cache-miss]: HTTP 200 in ${FIRST_TIME}s"

# 2. Semantically equivalent follow-up request should hit the cache cleanly.
send_prompt "Explain in one short sentence why the sky looks blue."
if [ "$HTTP_CODE" != "200" ]; then
  echo "FAIL [cache-hit]: expected HTTP 200, got $HTTP_CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.candidates[0].content.parts[0].text | type == "string" and length > 0' "$BODY_FILE" >/dev/null; then
  echo "FAIL [cache-hit]: response missing generated text" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
SECOND_TIME="$TIME_TOTAL"
echo "PASS [cache-hit]: HTTP 200 in ${SECOND_TIME}s (first request: ${FIRST_TIME}s)"

echo "All llm-semantic-cache-v2 smoke tests passed!"
