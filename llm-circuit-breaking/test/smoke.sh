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
BASE_URL="https://${APIGEE_HOST%/}/v1/samples/llm-circuit-breaking"
GEN_ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_P1}/locations/${REGION_P1}/publishers/google/models/${MODEL}:generateContent"
STREAM_ENDPOINT="${BASE_URL}/v1/projects/${PROJECT_P1}/locations/${REGION_P1}/publishers/google/models/${MODEL}:streamGenerateContent"
APIGEE_API="https://apigee.googleapis.com/v1/organizations/${APIGEE_PROJECT}"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running llm-circuit-breaking smoke tests against $BASE_URL"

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

# 2. Live Vertex AI generateContent request through primary/secondary pool.
PAYLOAD='{"contents":[{"role":"user","parts":[{"text":"Reply with one short word: ok."}]}],"generationConfig":{"maxOutputTokens":32,"temperature":0.1,"thinkingConfig":{"thinkingBudget":0}}}'
BODY_FILE="$TMP_DIR/generate.json"
CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  --data "$PAYLOAD" \
  "$GEN_ENDPOINT")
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
echo "PASS [generate-content]: HTTP 200 with generated candidate text"

# 3. Live Vertex AI streamGenerateContent request (matching notebook endpoint).
BODY_FILE="$TMP_DIR/stream.json"
CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  --data "$PAYLOAD" \
  "$STREAM_ENDPOINT")
if [ "$CODE" != "200" ]; then
  echo "FAIL [stream-generate-content]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e 'type == "array" and length > 0 and (.[0].candidates[0].content.parts[0].text | type == "string")' "$BODY_FILE" >/dev/null; then
  echo "FAIL [stream-generate-content]: unexpected streamed JSON response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [stream-generate-content]: HTTP 200 with streamed Vertex AI response"

# 4. Verify analytics Data Collectors and LLM Target Report exist.
for dc_name in dc_target_pool dc_balanced_target_project dc_balanced_target_region; do
  DC_CODE=$(curl -sS -o /dev/null -w "%{http_code}" \
    -H "Authorization: Bearer $TOKEN" \
    "${APIGEE_API}/datacollectors/${dc_name}")
  if [ "$DC_CODE" != "200" ]; then
    echo "FAIL [analytics]: Data Collector $dc_name missing (HTTP $DC_CODE)" >&2
    exit 1
  fi
done
REPORT_FOUND=$(curl -fsS \
  -H "Authorization: Bearer $TOKEN" \
  -H "Accept: application/json" \
  "${APIGEE_API}/reports?expand=true" \
  | jq -r 'any(.qualifier[]?; .displayName == "LLM Target Report")')
if [ "$REPORT_FOUND" != "true" ]; then
  echo "FAIL [analytics]: LLM Target Report not found" >&2
  exit 1
fi
echo "PASS [analytics]: verified Data Collectors and LLM Target Report"

echo "All llm-circuit-breaking smoke tests passed!"
