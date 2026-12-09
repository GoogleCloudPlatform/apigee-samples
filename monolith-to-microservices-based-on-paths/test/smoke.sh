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

if [ -z "${APIGEE_HOST:-}" ]; then
  echo "No APIGEE_HOST variable set" >&2
  exit 1
fi

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/custom-routing"
HDR_FILE=$(mktemp)
BODY_FILE=$(mktemp)
MICRO_BODY=$(mktemp)
LEGACY_BODY=$(mktemp)
trap 'rm -f "$HDR_FILE" "$BODY_FILE" "$MICRO_BODY" "$LEGACY_BODY"' EXIT

assert_status() {
  local label="$1"
  local actual="$2"
  local expected="$3"
  if [ "$actual" != "$expected" ]; then
    echo "FAIL [$label]: expected HTTP $expected, got $actual" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
}

echo "1. Verifying CORS preflight on /migrated..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X OPTIONS \
  -H "Origin: https://example.com" \
  -H "Access-Control-Request-Method: GET" \
  "$BASE_URL/migrated")
if [ "$STATUS" != "204" ] && [ "$STATUS" != "200" ]; then
  echo "FAIL [cors-preflight]: expected 204 or 200, got $STATUS" >&2
  exit 1
fi
if ! grep -qi '^access-control-allow-origin:[[:space:]]*\*' "$HDR_FILE"; then
  echo "FAIL [cors-preflight]: expected Access-Control-Allow-Origin: *" >&2
  cat "$HDR_FILE" >&2
  exit 1
fi

echo "2. Verifying unrecognized path returns 404..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/invalid-path")
assert_status "invalid-path" "$STATUS" "404"
if ! jq -e '.error.code == 404 and .error.message == "Invalid Path"' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [invalid-path]: unexpected 404 JSON body" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "3. Verifying migrated exact path (/migrated) routes to Microservice..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$MICRO_BODY" -w "%{http_code}" "$BASE_URL/migrated")
if [ "$STATUS" != "200" ]; then
  echo "FAIL [migrated]: expected 200, got $STATUS" >&2
  cat "$MICRO_BODY" >&2
  exit 1
fi
if [[ "${MICROSERVICE_PATH:-}" == *"mocktarget.apigee.net/json"* ]]; then
  if ! jq -e '.firstName' "$MICRO_BODY" >/dev/null 2>&1; then
    echo "FAIL [migrated]: expected JSON payload from Microservice target" >&2
    cat "$MICRO_BODY" >&2
    exit 1
  fi
fi

echo "4. Verifying migrated wildcard paths (/address/123 and /sample/json) route to Microservice..."
for path in "/address/123" "/sample/json"; do
  STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL$path")
  assert_status "migrated-$path" "$STATUS" "200"
  if [[ "${MICROSERVICE_PATH:-}" == *"mocktarget.apigee.net/json"* ]]; then
    if ! jq -e '.firstName' "$BODY_FILE" >/dev/null 2>&1; then
      echo "FAIL [migrated-$path]: expected JSON payload from Microservice target" >&2
      cat "$BODY_FILE" >&2
      exit 1
    fi
  fi
done

echo "5. Verifying unmigrated paths (/still/legacy and /checking/a/b) route to Monolith..."
for path in "/still/legacy" "/checking/a/b"; do
  STATUS=$(curl -sS -o "$LEGACY_BODY" -w "%{http_code}" "$BASE_URL$path")
  if [ "$STATUS" != "200" ]; then
    echo "FAIL [legacy-$path]: expected 200, got $STATUS" >&2
    cat "$LEGACY_BODY" >&2
    exit 1
  fi
  if [[ "${LEGACY_PATH:-}" == *"mocktarget.apigee.net/xml"* ]]; then
    if ! grep -q '<root>' "$LEGACY_BODY"; then
      echo "FAIL [legacy-$path]: expected XML payload from Monolith target" >&2
      cat "$LEGACY_BODY" >&2
      exit 1
    fi
  fi
done

echo "All monolith-to-microservices-based-on-paths smoke tests passed."
