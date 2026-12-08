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
  echo "Required environment variable not set: APIGEE_HOST" >&2
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "Required command not found: curl" >&2
  exit 1
fi

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/cors"
ORIGIN="https://test-cors.org"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running cors smoke tests against $BASE_URL"

# 1. nocors endpoint returns HTTP 200 with no Access-Control-Allow-Origin header and no echoed request headers.
HEADERS_FILE="$TMP_DIR/nocors.headers"
BODY_FILE="$TMP_DIR/nocors.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "Origin: $ORIGIN" \
  -H "X-Probe-Secret: should-not-echo" \
  "${BASE_URL}/nocors")
if [ "$CODE" != "200" ]; then
  echo "FAIL [nocors]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if grep -qi '^access-control-allow-origin:' "$HEADERS_FILE"; then
  echo "FAIL [nocors]: unexpected Access-Control-Allow-Origin header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if grep -qi '^x-probe-secret:' "$HEADERS_FILE"; then
  echo "FAIL [nocors]: loopback response echoed inbound request header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [nocors]: HTTP 200 without CORS headers and zero reflected request headers"

# 2. enabled endpoint returns HTTP 200 with Access-Control-Allow-Origin matching Origin.
HEADERS_FILE="$TMP_DIR/enabled.headers"
BODY_FILE="$TMP_DIR/enabled.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "Origin: $ORIGIN" \
  -H "X-Probe-Secret: should-not-echo" \
  "${BASE_URL}/enabled")
if [ "$CODE" != "200" ]; then
  echo "FAIL [enabled-get]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi "^access-control-allow-origin:[[:space:]]*${ORIGIN}" "$HEADERS_FILE"; then
  echo "FAIL [enabled-get]: missing Access-Control-Allow-Origin: $ORIGIN" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if grep -qi '^x-probe-secret:' "$HEADERS_FILE"; then
  echo "FAIL [enabled-get]: loopback response echoed inbound request header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [enabled-get]: HTTP 200 with Access-Control-Allow-Origin and zero reflected request headers"

# 3. OPTIONS preflight on enabled endpoint allows custom header foo and caches for MaxAge=3600.
HEADERS_FILE="$TMP_DIR/preflight.headers"
BODY_FILE="$TMP_DIR/preflight.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -X OPTIONS \
  -H "Origin: $ORIGIN" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: foo" \
  "${BASE_URL}/enabled")
if [ "$CODE" != "200" ] && [ "$CODE" != "204" ]; then
  echo "FAIL [enabled-preflight]: expected HTTP 200 or 204, got $CODE" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if ! grep -qi "^access-control-allow-origin:[[:space:]]*${ORIGIN}" "$HEADERS_FILE"; then
  echo "FAIL [enabled-preflight]: missing Access-Control-Allow-Origin header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if ! grep -qi '^access-control-allow-headers:.*foo' "$HEADERS_FILE"; then
  echo "FAIL [enabled-preflight]: missing foo in Access-Control-Allow-Headers" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if ! grep -qi '^access-control-max-age:[[:space:]]*3600' "$HEADERS_FILE"; then
  echo "FAIL [enabled-preflight]: expected Access-Control-Max-Age: 3600" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [enabled-preflight]: HTTP $CODE with CORS preflight headers"

echo "All cors smoke tests passed!"
