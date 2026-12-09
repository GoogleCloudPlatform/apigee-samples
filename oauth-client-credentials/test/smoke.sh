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

for var in APIGEE_HOST APP_CLIENT_ID APP_CLIENT_SECRET; do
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

echo "1. Obtaining OAuth 2.0 access token via POST /token..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -u "$APP_CLIENT_ID:$APP_CLIENT_SECRET" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=client_credentials" \
  "$BASE_URL/token")
assert_status "mint-token" "$STATUS" "200"
if ! jq -e '(.access_token | length > 0)' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [mint-token]: access_token missing in response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^cache-control:.*no-store' "$HDR_FILE"; then
  echo "FAIL [mint-token]: missing Cache-Control: no-store header" >&2
  exit 1
fi
ACCESS_TOKEN=$(jq -r '.access_token' "$BODY_FILE")

echo "2. Accessing protected resource with valid token (and verifying non-reflection)..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "X-Probe: should-not-echo" \
  "$BASE_URL/resource")
assert_status "valid-token" "$STATUS" "200"
if ! jq -e '.status == "success"' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [valid-token]: expected .status == \"success\"" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if grep -qi '^x-probe:' "$HDR_FILE"; then
  echo "FAIL [valid-token]: loopback response reflected inbound X-Probe header" >&2
  exit 1
fi

echo "3. Verifying invalid token is rejected with 401..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -H "Authorization: Bearer foobar" \
  "$BASE_URL/resource")
assert_status "invalid-token" "$STATUS" "401"
if ! jq -e '.fault.detail.errorcode == "keymanagement.service.invalid_access_token"' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [invalid-token]: unexpected 401 error payload" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "4. Verifying unknown path returns 404..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/unknown")
assert_status "unknown-path" "$STATUS" "404"

echo "All oauth-client-credentials smoke tests passed."
