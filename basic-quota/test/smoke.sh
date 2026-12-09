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

for var in APIGEE_HOST CLIENT_ID_1 CLIENT_ID_2; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/basic-quota"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "1. Verifying missing API key is rejected with sanitized 401..."
STATUS=$(curl -sS -o "$TMP_DIR/unauth" -w "%{http_code}" "$BASE_URL")
if [ "$STATUS" != "401" ]; then
  echo "Expected HTTP 401 without API key, got $STATUS" >&2
  cat "$TMP_DIR/unauth" >&2
  exit 1
fi
if ! jq -e '.error.code == 401' "$TMP_DIR/unauth" >/dev/null; then
  echo "Unexpected error payload for missing API key:" >&2
  cat "$TMP_DIR/unauth" >&2
  exit 1
fi

echo "2. Testing trial app (CLIENT_ID_1) quota of 10 requests per minute..."
# If re-run immediately after exhausting the previous 1-minute window, wait for reset.
WAIT_ATTEMPTS=0
FIRST_STATUS=$(curl -sS -D "$TMP_DIR/headers1" -o "$TMP_DIR/body1" -w "%{http_code}" \
  -H "x-apikey: $CLIENT_ID_1" \
  -H "X-Client-Secret: should-not-reflect" \
  "$BASE_URL")
while [ "$FIRST_STATUS" = "429" ] && ((WAIT_ATTEMPTS < 14)); do
  echo "Trial quota currently exhausted from a recent run; waiting 5s for window reset..."
  sleep 5
  WAIT_ATTEMPTS=$((WAIT_ATTEMPTS + 1))
  FIRST_STATUS=$(curl -sS -D "$TMP_DIR/headers1" -o "$TMP_DIR/body1" -w "%{http_code}" \
    -H "x-apikey: $CLIENT_ID_1" \
    -H "X-Client-Secret: should-not-reflect" \
    "$BASE_URL")
done

if [ "$FIRST_STATUS" != "200" ]; then
  echo "Expected HTTP 200 on first trial request, got $FIRST_STATUS" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi
if ! jq -e '.status == "success" and .allowed == "10"' "$TMP_DIR/body1" >/dev/null; then
  echo "Unexpected JSON payload on first trial request:" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi
if grep -qi '^x-client-secret:' "$TMP_DIR/headers1"; then
  echo "Loopback response reflected inbound X-Client-Secret header" >&2
  cat "$TMP_DIR/headers1" >&2
  exit 1
fi

REMAINING=$(jq -r '.available | tonumber' "$TMP_DIR/body1")
for ((i = 1; i <= REMAINING; i++)); do
  STATUS=$(curl -sS -o "$TMP_DIR/body_loop" -w "%{http_code}" \
    -H "x-apikey: $CLIENT_ID_1" \
    "$BASE_URL")
  if [ "$STATUS" != "200" ]; then
    echo "Expected HTTP 200 on trial request $((i + 1)), got $STATUS" >&2
    cat "$TMP_DIR/body_loop" >&2
    exit 1
  fi
  if ! jq -e '.status == "success" and .allowed == "10"' "$TMP_DIR/body_loop" >/dev/null; then
    echo "Unexpected JSON payload on trial request $((i + 1)):" >&2
    cat "$TMP_DIR/body_loop" >&2
    exit 1
  fi
done

echo "3. Verifying next trial request exceeds quota (HTTP 429)..."
STATUS=$(curl -sS -o "$TMP_DIR/body_429" -w "%{http_code}" \
  -H "x-apikey: $CLIENT_ID_1" \
  "$BASE_URL")
if [ "$STATUS" != "429" ]; then
  echo "Expected HTTP 429 when trial quota exceeded, got $STATUS" >&2
  cat "$TMP_DIR/body_429" >&2
  exit 1
fi
if ! jq -e '.status == "quota exceeded" and .limit == "10" and .timeUnit == "minute"' "$TMP_DIR/body_429" >/dev/null; then
  echo "Unexpected 429 quota exceeded payload:" >&2
  cat "$TMP_DIR/body_429" >&2
  exit 1
fi

echo "4. Testing premium app (CLIENT_ID_2) isolated quota (1000/hour, legacy ?apikey= compatibility)..."
STATUS=$(curl -sS -o "$TMP_DIR/body_prem" -w "%{http_code}" "${BASE_URL}?apikey=${CLIENT_ID_2}")
if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200 for premium app, got $STATUS" >&2
  cat "$TMP_DIR/body_prem" >&2
  exit 1
fi
if ! jq -e '.status == "success" and .allowed == "1000"' "$TMP_DIR/body_prem" >/dev/null; then
  echo "Unexpected JSON payload for premium app:" >&2
  cat "$TMP_DIR/body_prem" >&2
  exit 1
fi

echo "All basic-quota smoke tests passed."
