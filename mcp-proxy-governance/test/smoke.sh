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

if [ -z "${BASIC_API_KEY:-}" ] || [ -z "${ADMIN_API_KEY:-}" ]; then
  echo "Both BASIC_API_KEY and ADMIN_API_KEY must be set." >&2
  exit 1
fi

BASE_URL="https://$APIGEE_HOST/v1/samples/mcp-proxy-governance"
TMP_BODY="$(mktemp)"
trap 'rm -f "$TMP_BODY"' EXIT

post_mcp() {
  local api_key="$1"
  local payload="$2"
  local headers=(-H "Content-Type: application/json")
  if [ -n "$api_key" ]; then
    headers+=(-H "x-apikey: $api_key")
  fi
  local status
  status=$(curl -sS -o "$TMP_BODY" -w "%{http_code}" -X POST "$BASE_URL" "${headers[@]}" -d "$payload" 2>/dev/null || true)
  echo "${status:-000}"
}

echo "1. Verify missing API key is rejected (401)..."
STATUS=$(post_mcp "" '{"jsonrpc":"2.0","id":1,"method":"tools/list"}')
if [ "$STATUS" != "401" ]; then
  echo "FAIL: Expected 401 without API key, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (HTTP 401)"

echo "2. Verify Basic product tools/list filters out admin_reset..."
STATUS=$(post_mcp "$BASIC_API_KEY" '{"jsonrpc":"2.0","id":2,"method":"tools/list"}')
if [ "$STATUS" != "200" ]; then
  echo "FAIL: Expected 200 for basic tools/list, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
BASIC_TOOLS=$(jq -r '[.result.tools[].name] | sort | join(",")' "$TMP_BODY")
if [ "$BASIC_TOOLS" != "get_stock_price,get_weather" ]; then
  echo "FAIL: Expected filtered tools 'get_stock_price,get_weather', got '$BASIC_TOOLS': $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (filtered tools: $BASIC_TOOLS)"

echo "3. Verify Admin product tools/list returns all 3 tools..."
STATUS=$(post_mcp "$ADMIN_API_KEY" '{"jsonrpc":"2.0","id":3,"method":"tools/list"}')
if [ "$STATUS" != "200" ]; then
  echo "FAIL: Expected 200 for admin tools/list, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
ADMIN_TOOLS=$(jq -r '[.result.tools[].name] | sort | join(",")' "$TMP_BODY")
if [ "$ADMIN_TOOLS" != "admin_reset,get_stock_price,get_weather" ]; then
  echo "FAIL: Expected all 3 tools for admin, got '$ADMIN_TOOLS': $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (admin tools: $ADMIN_TOOLS)"

echo "4. Verify Basic product cannot call admin_reset (401)..."
STATUS=$(post_mcp "$BASIC_API_KEY" '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"admin_reset","arguments":{"scope":"cache"}}}')
if [ "$STATUS" != "401" ]; then
  echo "FAIL: Expected 401 for unauthorized tool call, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (HTTP 401)"

echo "5. Verify Admin product can call admin_reset (200)..."
STATUS=$(post_mcp "$ADMIN_API_KEY" '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"admin_reset","arguments":{"scope":"cache"}}}')
if [ "$STATUS" != "200" ]; then
  echo "FAIL: Expected 200 for admin tool call, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (HTTP 200)"

echo "6. Verify per-tool quota on get_stock_price (limit 2/min -> 429)..."
HIT_429=false
for i in 1 2 3 4; do
  STATUS=$(post_mcp "$BASIC_API_KEY" "{\"jsonrpc\":\"2.0\",\"id\":10$i,\"method\":\"tools/call\",\"params\":{\"name\":\"get_stock_price\",\"arguments\":{\"ticker\":\"GOOGL\"}}}")
  if [ "$STATUS" = "429" ]; then
    HIT_429=true
    break
  elif [ "$STATUS" != "200" ]; then
    echo "FAIL: Unexpected status $STATUS on get_stock_price call $i: $(cat "$TMP_BODY")" >&2
    exit 1
  fi
done
if [ "$HIT_429" != "true" ]; then
  echo "FAIL: Expected 429 per-tool quota violation for get_stock_price within 4 calls." >&2
  exit 1
fi
echo "   PASS (per-tool quota triggered HTTP 429)"

echo "7. Verify independent quota isolation on get_weather (still 200)..."
STATUS=$(post_mcp "$BASIC_API_KEY" '{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"get_weather","arguments":{"city":"Mountain View"}}}')
if [ "$STATUS" != "200" ]; then
  echo "FAIL: Expected 200 for get_weather after get_stock_price quota hit, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (HTTP 200)"

echo "All mcp-proxy-governance tests passed."
