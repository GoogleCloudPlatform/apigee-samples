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

if [ -n "${PROXY_URL:-}" ]; then
  case "$PROXY_URL" in
  http://* | https://*) BASE_URL="${PROXY_URL%/}" ;;
  *) BASE_URL="https://${PROXY_URL%/}" ;;
  esac
elif [ -n "${APIGEE_HOST:-}" ]; then
  BASE_URL="https://${APIGEE_HOST%/}/v1/samples/spike-arrest"
else
  echo "Set PROXY_URL or APIGEE_HOST before running smoke tests." >&2
  exit 1
fi

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

RUN_ID="smoke-$(date +%s)-$$"

request() {
  local headers_file="$TMP_DIR/headers.txt"
  local body_file="$TMP_DIR/body.txt"
  HTTP_CODE=$(curl -sS -D "$headers_file" -o "$body_file" -w "%{http_code}" "$@" "$BASE_URL")
  HEADERS_FILE="$headers_file"
  BODY_FILE="$body_file"
}

echo "Running smoke tests against $BASE_URL"

# 1. Single request within limit returns 200 with expected JSON and clean loopback headers.
request -H "api_key: ${RUN_ID}-single" -H "x-smoke-probe: do-not-echo"
if [ "$HTTP_CODE" != "200" ]; then
  echo "FAIL [single]: expected HTTP 200, got $HTTP_CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
jq -e '.status == "success" and .message == "Request processed successfully" and (.timestamp | tostring | length > 0)' "$BODY_FILE" >/dev/null
if ! grep -qi '^x-content-type-options:[[:space:]]*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [single]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if grep -qi '^x-smoke-probe:' "$HEADERS_FILE"; then
  echo "FAIL [single]: inbound request header echoed back in response" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [single]: HTTP 200 with expected JSON payload and clean response headers"

# 2. Rapid burst for the same api_key triggers HTTP 429 RATE_LIMITED.
HIT_429=false
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  request -H "api_key: ${RUN_ID}-burst"
  if [ "$HTTP_CODE" = "429" ]; then
    jq -e '.error.code == "429" and .error.status == "RATE_LIMITED" and (.error.message | contains("Spike arrest limit exceeded"))' "$BODY_FILE" >/dev/null
    if ! grep -qi '^x-content-type-options:[[:space:]]*nosniff' "$HEADERS_FILE"; then
      echo "FAIL [burst]: missing X-Content-Type-Options: nosniff header on 429 response" >&2
      cat "$HEADERS_FILE" >&2
      exit 1
    fi
    HIT_429=true
    break
  fi
done
if [ "$HIT_429" != "true" ]; then
  echo "FAIL [burst]: expected at least one HTTP 429 response across 15 rapid requests" >&2
  exit 1
fi
echo "PASS [burst]: HTTP 429 with RATE_LIMITED JSON payload"

# 3. Different api_key is isolated from the throttled client bucket.
request -H "api_key: ${RUN_ID}-isolated"
if [ "$HTTP_CODE" != "200" ]; then
  echo "FAIL [isolation]: expected HTTP 200 for separate api_key, got $HTTP_CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
jq -e '.status == "success"' "$BODY_FILE" >/dev/null
echo "PASS [isolation]: distinct api_key succeeded while previous client was rate limited"

# 4. Weighted requests consume multiple units and trigger HTTP 429.
WEIGHTED_429=false
for _ in 1 2 3 4 5 6; do
  request -H "api_key: ${RUN_ID}-weighted" -H "weight: 5"
  if [ "$HTTP_CODE" = "429" ]; then
    jq -e '.error.code == "429" and .error.status == "RATE_LIMITED"' "$BODY_FILE" >/dev/null
    WEIGHTED_429=true
    break
  fi
done
if [ "$WEIGHTED_429" != "true" ]; then
  echo "FAIL [weight]: expected HTTP 429 with weight=5 requests" >&2
  exit 1
fi
echo "PASS [weight]: weighted requests triggered HTTP 429"

echo "All spike-arrest smoke tests passed!"
