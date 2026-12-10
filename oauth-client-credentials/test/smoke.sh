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

for var in APIGEE_HOST APP_READ_SCOPE_CLIENT_ID APP_READ_SCOPE_CLIENT_SECRET APP_WRITE_SCOPE_CLIENT_ID APP_WRITE_SCOPE_CLIENT_SECRET; do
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

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/oauth-client-credentials"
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

assert_jq() {
  local label="$1"
  local expr="$2"
  if ! jq -e "$expr" "$BODY_FILE" >/dev/null 2>&1; then
    echo "FAIL [$label]: jq assertion failed: $expr" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
}

echo "1. Minting default client_credentials token (without explicit scope parameter)..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -u "$APP_READ_SCOPE_CLIENT_ID:$APP_READ_SCOPE_CLIENT_SECRET" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=client_credentials" \
  "$BASE_URL/token")
assert_status "mint-default" "$STATUS" "200"
assert_jq "mint-default" '(.access_token | length > 0)'
if ! grep -qi '^cache-control:.*no-store' "$HDR_FILE"; then
  echo "FAIL [mint-default]: missing Cache-Control: no-store header" >&2
  exit 1
fi
DEFAULT_TOKEN=$(jq -r '.access_token' "$BODY_FILE")

echo "2. Default token GET /resource succeeds (200) and does not reflect headers..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "Authorization: Bearer $DEFAULT_TOKEN" \
  -H "X-Probe: should-not-echo" \
  "$BASE_URL/resource")
assert_status "default-get" "$STATUS" "200"
assert_jq "default-get" '.status == "success"'
if grep -qi '^x-probe:' "$HDR_FILE"; then
  echo "FAIL [default-get]: loopback response reflected inbound X-Probe header" >&2
  exit 1
fi

echo "3. Minting explicit read-scoped access token..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -u "$APP_READ_SCOPE_CLIENT_ID:$APP_READ_SCOPE_CLIENT_SECRET" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=client_credentials&scope=read" \
  "$BASE_URL/token")
assert_status "mint-read" "$STATUS" "200"
assert_jq "mint-read" '(.access_token | length > 0)'
READ_TOKEN=$(jq -r '.access_token' "$BODY_FILE")

echo "4. Read token POST /resource rejected with 403 InsufficientScope..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Authorization: Bearer $READ_TOKEN" \
  "$BASE_URL/resource")
assert_status "read-post-reject" "$STATUS" "403"
assert_jq "read-post-reject" '.fault.detail.errorcode == "steps.oauth.v2.InsufficientScope"'

echo "5. Minting write-scoped access token..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -u "$APP_WRITE_SCOPE_CLIENT_ID:$APP_WRITE_SCOPE_CLIENT_SECRET" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=client_credentials&scope=write" \
  "$BASE_URL/token")
assert_status "mint-write" "$STATUS" "200"
assert_jq "mint-write" '(.access_token | length > 0)'
WRITE_TOKEN=$(jq -r '.access_token' "$BODY_FILE")

echo "6. Write token GET /resource and POST /resource both succeed (200)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -H "Authorization: Bearer $WRITE_TOKEN" \
  "$BASE_URL/resource")
assert_status "write-get" "$STATUS" "200"
assert_jq "write-get" '.status == "success"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Authorization: Bearer $WRITE_TOKEN" \
  "$BASE_URL/resource")
assert_status "write-post" "$STATUS" "200"
assert_jq "write-post" '.status == "success"'

echo "7. Invalid token rejected with 401..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -H "Authorization: Bearer foobar" \
  "$BASE_URL/resource")
assert_status "invalid-token" "$STATUS" "401"
assert_jq "invalid-token" '.fault.detail.errorcode == "keymanagement.service.invalid_access_token"'

echo "8. Unknown path returns 404..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/unknown")
assert_status "unknown-path" "$STATUS" "404"

echo "All oauth-client-credentials smoke tests passed."
