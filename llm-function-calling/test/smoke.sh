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

for var in PROJECT_ID APIGEE_HOST; do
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

export PATH="$PATH:$HOME/.apigeecli/bin"
if [ -z "${APIKEY:-}" ]; then
  if [ -z "${TOKEN:-}" ]; then
    TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
  fi
  APIKEY=$(apigeecli apps get -n "llm-function-calling-app" -o "$PROJECT_ID" --token "$TOKEN" --disable-check \
    | jq -r 'if type == "array" then (.[0].credentials[0].consumerKey // empty) else empty end')
fi

if [ -z "$APIKEY" ] || [ "$APIKEY" = "null" ]; then
  echo "Unable to resolve APIKEY for llm-function-calling-app" >&2
  exit 1
fi

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/llm-function-calling"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running llm-function-calling smoke tests against $BASE_URL"

# 1. Missing API key must be rejected with HTTP 401 and security headers.
HEADERS_FILE="$TMP_DIR/auth.headers"
BODY_FILE="$TMP_DIR/auth.body"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" "${BASE_URL}/products")
if [ "$CODE" != "401" ]; then
  echo "FAIL [auth-guard]: expected HTTP 401, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^x-content-type-options:.*nosniff' "$HEADERS_FILE"; then
  echo "FAIL [auth-guard]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [auth-guard]: HTTP 401 with sanitized security headers"

# 2. GET /products returns full catalog of 9 products and does not echo x-apikey.
HEADERS_FILE="$TMP_DIR/all.headers"
BODY_FILE="$TMP_DIR/all.json"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "x-apikey: $APIKEY" \
  "${BASE_URL}/products")
if [ "$CODE" != "200" ]; then
  echo "FAIL [list-products]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.products | length == 9' "$BODY_FILE" >/dev/null; then
  echo "FAIL [list-products]: expected 9 products" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if grep -qi '^x-apikey:' "$HEADERS_FILE"; then
  echo "FAIL [list-products]: loopback response echoed inbound x-apikey header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if ! grep -qi '^content-type:.*application/json' "$HEADERS_FILE"; then
  echo "FAIL [list-products]: expected Content-Type: application/json" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [list-products]: HTTP 200 with 9 products and zero reflected request headers"

# 3. GET /products/8 returns Bamboo Glass Jar.
BODY_FILE="$TMP_DIR/one.json"
CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -H "x-apikey: $APIKEY" \
  "${BASE_URL}/products/8")
if [ "$CODE" != "200" ]; then
  echo "FAIL [get-product]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.products | length == 1 and .[0].id == 8 and .[0].name == "Bamboo Glass Jar"' "$BODY_FILE" >/dev/null; then
  echo "FAIL [get-product]: unexpected payload for product 8" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [get-product]: HTTP 200 returning product 8 (Bamboo Glass Jar)"

# 4. GET /products/999 returns empty products array.
BODY_FILE="$TMP_DIR/missing.json"
CODE=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -H "x-apikey: $APIKEY" \
  "${BASE_URL}/products/999")
if [ "$CODE" != "200" ]; then
  echo "FAIL [missing-product]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! jq -e '.products | length == 0' "$BODY_FILE" >/dev/null; then
  echo "FAIL [missing-product]: expected empty products array" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [missing-product]: HTTP 200 returning empty products array"

echo "All llm-function-calling smoke tests passed!"
