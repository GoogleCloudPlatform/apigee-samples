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

if [ -z "${APIGEE_HOST:-}" ] && [ -z "${PROXY_URL:-}" ]; then
  echo "No APIGEE_HOST or PROXY_URL variable set" >&2
  exit 1
fi

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

if [ -n "${PROXY_URL:-}" ]; then
  BASE_URL="https://${PROXY_URL#https://}"
else
  BASE_URL="https://${APIGEE_HOST%/}/v1/samples/json-web-tokens"
fi

HDR_FILE=$(mktemp)
BODY_FILE=$(mktemp)
trap 'rm -f "$HDR_FILE" "$BODY_FILE"' EXIT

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

echo "1. Generating RS256 signed JWT (and verifying non-reflection + no-store)..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "X-Probe: should-not-echo" \
  "$BASE_URL/generate-signed")
assert_status "generate-signed" "$STATUS" "200"
if ! jq -e '(.output_jwt | length > 0)' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [generate-signed]: output_jwt missing in JSON response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^cache-control:.*no-store' "$HDR_FILE"; then
  echo "FAIL [generate-signed]: missing Cache-Control: no-store header" >&2
  exit 1
fi
if grep -qi '^x-probe:' "$HDR_FILE"; then
  echo "FAIL [generate-signed]: loopback response reflected inbound X-Probe header" >&2
  exit 1
fi
SIGNED_JWT=$(jq -r '.output_jwt' "$BODY_FILE")

echo "2. Verifying signed JWT..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "JWT=$SIGNED_JWT" \
  "$BASE_URL/verify-signed")
assert_status "verify-signed" "$STATUS" "200"
if ! grep -q 'alg=RS256' "$BODY_FILE" || ! grep -q 'iss=urn://apigee' "$BODY_FILE"; then
  echo "FAIL [verify-signed]: expected alg=RS256 and iss=urn://apigee" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "3. Verifying tampered signed JWT is rejected with sanitized error..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "JWT=${SIGNED_JWT}tampered" \
  "$BASE_URL/verify-signed")
if [ "$STATUS" != "401" ] && [ "$STATUS" != "500" ]; then
  echo "FAIL [verify-signed-tampered]: expected 401 or 500, got $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.error.message == "Token processing failed."' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [verify-signed-tampered]: expected sanitized JSON fault body" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "4. Generating RSA-OAEP-256 / A128GCM encrypted JWT..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST "$BASE_URL/generate-encrypted")
assert_status "generate-encrypted" "$STATUS" "200"
if ! jq -e '(.output_jwt | length > 0)' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [generate-encrypted]: output_jwt missing in JSON response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
ENCRYPTED_JWT=$(jq -r '.output_jwt' "$BODY_FILE")

echo "5. Verifying encrypted JWT..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "JWT=$ENCRYPTED_JWT" \
  "$BASE_URL/verify-encrypted")
assert_status "verify-encrypted" "$STATUS" "200"
if ! grep -q 'enc=A128GCM' "$BODY_FILE" || ! grep -q 'alg=RSA-OAEP-256' "$BODY_FILE"; then
  echo "FAIL [verify-encrypted]: expected enc=A128GCM and alg=RSA-OAEP-256" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "6. Verifying GET /public-key returns PEM public key and GET /private-key returns 404..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/public-key")
assert_status "public-key" "$STATUS" "200"
if ! grep -q 'BEGIN PUBLIC KEY' "$BODY_FILE"; then
  echo "FAIL [public-key]: expected PEM public key" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/private-key")
assert_status "private-key-disabled" "$STATUS" "404"

echo "All json-web-tokens smoke tests passed."
