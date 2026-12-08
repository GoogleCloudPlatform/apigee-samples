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

for var in PROJECT REGION APIGEE_HOST BRONZE_KEY SILVER_KEY; do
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

MODEL="${MODEL:-gemini-2.5-flash}"
ENDPOINT="https://${APIGEE_HOST%/}/v2/samples/llm-token-limits/v1/projects/${PROJECT}/locations/${REGION}/publishers/google/models/${MODEL}:generateContent"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

call_model() {
  local api_key="$1"
  local prompt="$2"
  local max_tokens="$3"
  local payload_file="$TMP_DIR/payload.json"
  local headers_file="$TMP_DIR/headers.txt"
  local body_file="$TMP_DIR/body.txt"

  jq -n \
    --arg prompt "$prompt" \
    --argjson max_tokens "$max_tokens" \
    '{
      contents: [{role: "user", parts: [{text: $prompt}]}],
      generationConfig: {
        maxOutputTokens: $max_tokens,
        temperature: 0.2,
        thinkingConfig: {thinkingBudget: 0}
      }
    }' >"$payload_file"

  local -a auth_headers=(-H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json")
  if [ -n "$api_key" ]; then
    auth_headers+=(-H "x-apikey: $api_key")
  fi

  HTTP_CODE=$(curl -sS -D "$headers_file" -o "$body_file" -w "%{http_code}" \
    -X POST "${auth_headers[@]}" \
    --data @"$payload_file" \
    "$ENDPOINT")
  HEADERS_FILE="$headers_file"
  BODY_FILE="$body_file"
}

echo "Running smoke tests against $ENDPOINT"

# 1. Request without x-apikey returns HTTP 401 with sanitized error headers.
call_model "" "Reply with OK." 16
if [ "$HTTP_CODE" != "401" ]; then
  echo "FAIL [auth]: expected HTTP 401 without x-apikey, got $HTTP_CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^x-content-type-options:[[:space:]]*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [auth]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [auth]: rejected missing API key with HTTP 401"

# 2. Bronze key succeeds within its 2000-token quota and returns usageMetadata.
# Retry briefly on 401 in case newly created API product credentials are still propagating.
for _ in 1 2 3 4 5 6; do
  call_model "$BRONZE_KEY" "Reply with the single word OK." 64
  if [ "$HTTP_CODE" = "200" ]; then
    break
  fi
  if [ "$HTTP_CODE" != "401" ]; then
    break
  fi
  sleep 5
done
if [ "$HTTP_CODE" != "200" ]; then
  echo "FAIL [bronze-ok]: expected HTTP 200 for Bronze key, got $HTTP_CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
CANDIDATE_TOKENS=$(jq -r '.usageMetadata.candidatesTokenCount // 0' "$BODY_FILE")
jq -e '(.candidates[0].content.parts[0].text | length > 0) and (.usageMetadata.candidatesTokenCount > 0)' "$BODY_FILE" >/dev/null
echo "PASS [bronze-ok]: HTTP 200 (candidatesTokenCount=$CANDIDATE_TOKENS)"

# 3. Exhaust Bronze key's 2000-token window and verify HTTP 429 RESOURCE_EXHAUSTED.
HIT_429=false
TOTAL_BRONZE_TOKENS="$CANDIDATE_TOKENS"
LONG_PROMPT="Write an exhaustive, multi-section technical monograph explaining Rayleigh scattering, atmospheric optics, Mie scattering, human color perception, sunset color transitions, and experimental physics proofs for why the sky is blue. Include detailed equations and historical background."
for _ in 1 2 3 4 5 6; do
  call_model "$BRONZE_KEY" "$LONG_PROMPT" 2048
  if [ "$HTTP_CODE" = "429" ]; then
    jq -e '.error.code == 429 and .error.status == "RESOURCE_EXHAUSTED"' "$BODY_FILE" >/dev/null
    if ! grep -qi '^x-content-type-options:[[:space:]]*nosniff' "$HEADERS_FILE"; then
      echo "FAIL [bronze-429]: missing X-Content-Type-Options: nosniff header" >&2
      cat "$HEADERS_FILE" >&2
      exit 1
    fi
    HIT_429=true
    break
  elif [ "$HTTP_CODE" = "200" ]; then
    STEP_TOKENS=$(jq -r '.usageMetadata.candidatesTokenCount // 0' "$BODY_FILE")
    TOTAL_BRONZE_TOKENS=$((TOTAL_BRONZE_TOKENS + STEP_TOKENS))
  else
    echo "FAIL [bronze-429]: unexpected HTTP $HTTP_CODE while exhausting Bronze quota" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
done

if [ "$HIT_429" != "true" ]; then
  echo "FAIL [bronze-429]: expected HTTP 429 after exceeding 2000 Bronze tokens (accumulated=$TOTAL_BRONZE_TOKENS)" >&2
  exit 1
fi
echo "PASS [bronze-429]: Bronze key enforced HTTP 429 RESOURCE_EXHAUSTED (accumulated=$TOTAL_BRONZE_TOKENS tokens)"

# 4. Silver key (5000-token quota) still succeeds immediately after Bronze is throttled.
call_model "$SILVER_KEY" "Reply with the single word OK." 64
if [ "$HTTP_CODE" != "200" ]; then
  echo "FAIL [silver-ok]: expected HTTP 200 for Silver key, got $HTTP_CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
jq -e '(.candidates[0].content.parts[0].text | length > 0) and (.usageMetadata.candidatesTokenCount > 0)' "$BODY_FILE" >/dev/null
echo "PASS [silver-ok]: Silver key succeeded with HTTP 200 while Bronze was rate limited"

echo "All llm-token-limits-v2 smoke tests passed!"
