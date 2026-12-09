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

for var in APIGEE_HOST VIEWER_CLIENT_ID CREATOR_CLIENT_ID ADMIN_CLIENT_ID VIEWER_CLIENT_SECRET CREATOR_CLIENT_SECRET ADMIN_CLIENT_SECRET; do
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

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/apiproduct-operations"
OAUTH_URL="https://${APIGEE_HOST%/}/v1/samples/apiproduct-operations-oauth2-cc"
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

echo "=== API Key Operation Tests ==="

echo "1. Missing API key returns 401 FailedToResolveAPIKey..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/apikey/users")
assert_status "missing-apikey" "$STATUS" "401"
assert_jq "missing-apikey" '.fault.detail.errorcode == "steps.oauth.v2.FailedToResolveAPIKey"'

echo "2. Unknown API key resource returns 400..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -H "APIKEY: $VIEWER_CLIENT_ID" "$BASE_URL/apikey/unknown-resource")
assert_status "apikey-unknown-resource" "$STATUS" "400"
assert_jq "apikey-unknown-resource" '.response.message == "that request was unknown"'

echo "3. Viewer GET /apikey/users succeeds (200) and does not reflect request headers..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "APIKEY: $VIEWER_CLIENT_ID" \
  -H "X-Probe: should-not-echo" \
  "$BASE_URL/apikey/users")
assert_status "apikey-viewer-list" "$STATUS" "200"
assert_jq "apikey-viewer-list" '.status == "OK" and .verb == "GET" and .["apiproduct-operation-resource"] == "/*/users" and (has("request-header-apikey") | not)'
if grep -qi '^x-probe:' "$HDR_FILE"; then
  echo "FAIL [apikey-viewer-list]: loopback response reflected inbound X-Probe header" >&2
  exit 1
fi

echo "4. Creator GET /apikey/users rejected (401)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "APIKEY: $CREATOR_CLIENT_ID" "$BASE_URL/apikey/users")
assert_status "apikey-creator-list-reject" "$STATUS" "401"
assert_jq "apikey-creator-list-reject" '.fault.detail.errorcode == "oauth.v2.InvalidApiKeyForGivenResource"'

echo "5. Viewer GET /apikey/users/1234 succeeds (200)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "APIKEY: $VIEWER_CLIENT_ID" "$BASE_URL/apikey/users/1234")
assert_status "apikey-viewer-get" "$STATUS" "200"
assert_jq "apikey-viewer-get" '.status == "OK" and .verb == "GET" and .["apiproduct-operation-resource"] == "/*/users/*"'

echo "6. Creator GET /apikey/users/1234 rejected (401)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "APIKEY: $CREATOR_CLIENT_ID" "$BASE_URL/apikey/users/1234")
assert_status "apikey-creator-get-reject" "$STATUS" "401"
assert_jq "apikey-creator-get-reject" '.fault.detail.errorcode == "oauth.v2.InvalidApiKeyForGivenResource"'

echo "7. Viewer POST /apikey/users rejected (401)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST -H "APIKEY: $VIEWER_CLIENT_ID" -H "Content-Type: text/plain" -d "does-not-matter" "$BASE_URL/apikey/users")
assert_status "apikey-viewer-create-reject" "$STATUS" "401"
assert_jq "apikey-viewer-create-reject" '.fault.detail.errorcode == "oauth.v2.InvalidApiKeyForGivenResource"'

echo "8. Creator POST /apikey/users succeeds (200)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST -H "APIKEY: $CREATOR_CLIENT_ID" -H "Content-Type: text/plain" -d "does-not-matter" "$BASE_URL/apikey/users")
assert_status "apikey-creator-create" "$STATUS" "200"
assert_jq "apikey-creator-create" '.status == "OK" and .verb == "POST" and .["apiproduct-operation-resource"] == "/*/users"'

echo "9. Viewer and Creator DELETE /apikey/users/1234 rejected (401)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X DELETE -H "APIKEY: $VIEWER_CLIENT_ID" "$BASE_URL/apikey/users/1234")
assert_status "apikey-viewer-delete-reject" "$STATUS" "401"
assert_jq "apikey-viewer-delete-reject" '.fault.detail.errorcode == "oauth.v2.InvalidApiKeyForGivenResource"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X DELETE -H "APIKEY: $CREATOR_CLIENT_ID" "$BASE_URL/apikey/users/1234")
assert_status "apikey-creator-delete-reject" "$STATUS" "401"
assert_jq "apikey-creator-delete-reject" '.fault.detail.errorcode == "oauth.v2.InvalidApiKeyForGivenResource"'

echo "10. Admin DELETE /apikey/users/1234 succeeds (200)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X DELETE -H "APIKEY: $ADMIN_CLIENT_ID" "$BASE_URL/apikey/users/1234")
assert_status "apikey-admin-delete" "$STATUS" "200"
assert_jq "apikey-admin-delete" '.status == "OK" and .verb == "DELETE" and .["apiproduct-operation-resource"] == "/*/users/*"'

echo "=== OAuth 2.0 Token Issuer & Operation Tests ==="

echo "11. Missing token returns 401 InvalidAccessToken..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/token/users")
assert_status "missing-token" "$STATUS" "401"
assert_jq "missing-token" '.fault.detail.errorcode == "oauth.v2.InvalidAccessToken"'

echo "12. OAuth2 issuer rejects invalid grant_type (400) and unknown path (404)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST -u "$VIEWER_CLIENT_ID:$VIEWER_CLIENT_SECRET" \
  -H "Content-Type: application/x-www-form-urlencoded" -d "grant_type=invalid" "$OAUTH_URL/token")
assert_status "oauth-invalid-grant" "$STATUS" "400"
assert_jq "oauth-invalid-grant" '.error.message == "invalid grant type"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$OAUTH_URL/unknown")
assert_status "oauth-unknown" "$STATUS" "404"

mint_token() {
  local label="$1"
  local cid="$2"
  local csec="$3"
  local status
  status=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
    -u "$cid:$csec" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    -d "grant_type=client_credentials" \
    "$OAUTH_URL/token")
  assert_status "mint-$label" "$status" "200"
  assert_jq "mint-$label" '.token_type == "Bearer" and (.access_token | length > 0) and (.expires_in | type == "number") and (.issued_at | type == "number" and . >= 1000000000 and . < 10000000000)'
  if ! grep -qi '^cache-control:.*no-store' "$HDR_FILE"; then
    echo "FAIL [mint-$label]: missing Cache-Control: no-store header on token response" >&2
    exit 1
  fi
  jq -r '.access_token' "$BODY_FILE"
}

echo "13. Minting OAuth tokens for viewer, creator, and admin..."
VIEWER_TOKEN=$(mint_token "viewer" "$VIEWER_CLIENT_ID" "$VIEWER_CLIENT_SECRET")
CREATOR_TOKEN=$(mint_token "creator" "$CREATOR_CLIENT_ID" "$CREATOR_CLIENT_SECRET")
ADMIN_TOKEN=$(mint_token "admin" "$ADMIN_CLIENT_ID" "$ADMIN_CLIENT_SECRET")

echo "14. Unknown token resource returns 400..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "TOKEN: $VIEWER_TOKEN" "$BASE_URL/token/unknown-resource")
assert_status "token-unknown-resource" "$STATUS" "400"
assert_jq "token-unknown-resource" '.response.message == "that request was unknown"'

echo "15. Viewer GET /token/users succeeds (200) and Creator rejected (401)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "TOKEN: $VIEWER_TOKEN" "$BASE_URL/token/users")
assert_status "token-viewer-list" "$STATUS" "200"
assert_jq "token-viewer-list" '.status == "OK" and .verb == "GET" and (.["token-expires_in"] | type == "number") and .["apiproduct-operation-resource"] == "/*/users" and (has("request-header-token") | not)'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "TOKEN: $CREATOR_TOKEN" "$BASE_URL/token/users")
assert_status "token-creator-list-reject" "$STATUS" "401"
assert_jq "token-creator-list-reject" '.fault.detail.errorcode == "keymanagement.service.InvalidAPICallAsNoApiProductMatchFound"'

echo "16. Viewer GET /token/users/1234 succeeds (200) and Creator rejected (401)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "TOKEN: $VIEWER_TOKEN" "$BASE_URL/token/users/1234")
assert_status "token-viewer-get" "$STATUS" "200"
assert_jq "token-viewer-get" '.status == "OK" and .verb == "GET" and .["apiproduct-operation-resource"] == "/*/users/*"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "TOKEN: $CREATOR_TOKEN" "$BASE_URL/token/users/1234")
assert_status "token-creator-get-reject" "$STATUS" "401"
assert_jq "token-creator-get-reject" '.fault.detail.errorcode == "keymanagement.service.InvalidAPICallAsNoApiProductMatchFound"'

echo "17. Viewer POST /token/users rejected (401) and Creator succeeds (200)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST -H "TOKEN: $VIEWER_TOKEN" -H "Content-Type: text/plain" -d "does-not-matter" "$BASE_URL/token/users")
assert_status "token-viewer-create-reject" "$STATUS" "401"
assert_jq "token-viewer-create-reject" '.fault.detail.errorcode == "keymanagement.service.InvalidAPICallAsNoApiProductMatchFound"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST -H "TOKEN: $CREATOR_TOKEN" -H "Content-Type: text/plain" -d "does-not-matter" "$BASE_URL/token/users")
assert_status "token-creator-create" "$STATUS" "200"
assert_jq "token-creator-create" '.status == "OK" and .verb == "POST" and .["apiproduct-operation-resource"] == "/*/users"'

echo "18. Viewer and Creator DELETE /token/users/1234 rejected (401) and Admin succeeds (200)..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X DELETE -H "TOKEN: $VIEWER_TOKEN" "$BASE_URL/token/users/1234")
assert_status "token-viewer-delete-reject" "$STATUS" "401"
assert_jq "token-viewer-delete-reject" '.fault.detail.errorcode == "keymanagement.service.InvalidAPICallAsNoApiProductMatchFound"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X DELETE -H "TOKEN: $CREATOR_TOKEN" "$BASE_URL/token/users/1234")
assert_status "token-creator-delete-reject" "$STATUS" "401"
assert_jq "token-creator-delete-reject" '.fault.detail.errorcode == "keymanagement.service.InvalidAPICallAsNoApiProductMatchFound"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X DELETE -H "TOKEN: $ADMIN_TOKEN" "$BASE_URL/token/users/1234")
assert_status "token-admin-delete" "$STATUS" "200"
assert_jq "token-admin-delete" '.status == "OK" and .verb == "DELETE" and .["apiproduct-operation-resource"] == "/*/users/*"'

echo "All apiproduct-operations smoke tests passed."
