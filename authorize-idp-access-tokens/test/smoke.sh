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

for var in APIGEE_HOST IDP_APP_CLIENT_ID IDP_APP_CLIENT_SECRET; do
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

API_URL="https://${APIGEE_HOST%/}/v1/samples/authorize-idp-access-tokens"
OIDC_URL="https://${APIGEE_HOST%/}/v1/samples/oidc"
REDIRECT_URI="https://developers.google.com/oauthplayground/"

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

echo "1. Verifying mock OIDC JWKS endpoint returns RS256 public key..."
JWKS_READY=false
attempts=0
while ((attempts < 10)); do
  STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$OIDC_URL/.well-known/jwks.json")
  if [ "$STATUS" = "200" ] && jq -e '.keys[0].kid == "mock_key" and .keys[0].alg == "RS256" and (.keys[0].n | length > 0)' "$BODY_FILE" >/dev/null 2>&1; then
    JWKS_READY=true
    break
  fi
  echo "Waiting for mock_configuration property set propagation..."
  sleep 3
  attempts=$((attempts + 1))
done
if [ "$JWKS_READY" != "true" ]; then
  echo "FAIL [jwks]: JWKS endpoint did not return expected RS256 key" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "2. Verifying missing and invalid bearer tokens are rejected with sanitized 401..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$API_URL")
assert_status "missing-token" "$STATUS" "401"
if ! jq -e '.error.message == "Authorization failed."' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [missing-token]: expected sanitized 401 JSON body" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "Authorization: Bearer invalid.jwt.token" "$API_URL")
assert_status "invalid-token" "$STATUS" "401"

echo "3. Executing mock OIDC authorization code flow (/login -> /token)..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  --get \
  --data-urlencode "client_id=$IDP_APP_CLIENT_ID" \
  --data-urlencode "redirect_uri=$REDIRECT_URI" \
  --data-urlencode "scope=READ" \
  --data-urlencode "response_type=code" \
  "$OIDC_URL/login")
assert_status "oidc-login" "$STATUS" "302"

LOCATION=$(grep -i '^location:' "$HDR_FILE" | head -n 1 | sed -E 's/^[Ll]ocation:[[:space:]]*//' | tr -d '\r\n')
AUTH_CODE=$(printf '%s' "$LOCATION" | sed -nE 's/.*[?&]code=([^&]+).*/\1/p')
if [ -z "$AUTH_CODE" ]; then
  echo "FAIL [oidc-login]: could not extract authorization code from Location header: $LOCATION" >&2
  exit 1
fi

STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -u "$IDP_APP_CLIENT_ID:$IDP_APP_CLIENT_SECRET" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "grant_type=authorization_code" \
  --data-urlencode "code=$AUTH_CODE" \
  --data-urlencode "redirect_uri=$REDIRECT_URI" \
  "$OIDC_URL/token")
assert_status "oidc-token" "$STATUS" "200"
if ! jq -e '(.access_token | length > 0) and (.id_token | length > 0)' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [oidc-token]: access_token or id_token missing in response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^cache-control:.*no-store' "$HDR_FILE"; then
  echo "FAIL [oidc-token]: missing Cache-Control: no-store header" >&2
  exit 1
fi
IDP_ACCESS_TOKEN=$(jq -r '.access_token' "$BODY_FILE")

echo "4. Calling protected proxy with minted IdP JWT access token..."
AUTH_OK=false
attempts=0
while ((attempts < 18)); do
  STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
    -H "Authorization: Bearer $IDP_ACCESS_TOKEN" \
    "$API_URL")
  if [ "$STATUS" = "200" ]; then
    AUTH_OK=true
    break
  fi
  echo "Waiting for idp_configuration property set propagation (HTTP $STATUS)..."
  sleep 5
  attempts=$((attempts + 1))
done
if [ "$AUTH_OK" != "true" ]; then
  echo "FAIL [authorized-call]: expected HTTP 200, got $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.firstName' "$BODY_FILE" >/dev/null 2>&1; then
  echo "FAIL [authorized-call]: expected target JSON response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "All authorize-idp-access-tokens smoke tests passed."
