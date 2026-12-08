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

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/threat-protection"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "1. Testing RegularExpressionProtection blocks SQL injection in query parameter..."
STATUS=$(curl -sS -o "$TMP_DIR/body1" -w "%{http_code}" "${BASE_URL}/json?query=delete")
if [ "$STATUS" != "400" ]; then
  echo "Expected HTTP 400 for blocked query, got $STATUS" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi
jq -e '.error.code == 400' "$TMP_DIR/body1" >/dev/null
if grep -q "REGEX-Protection" "$TMP_DIR/body1"; then
  echo "Error response leaked internal policy name REGEX-Protection" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi

echo "2. Testing RegularExpressionProtection blocks case-variant query parameter..."
STATUS=$(curl -sS -o "$TMP_DIR/body2" -w "%{http_code}" "${BASE_URL}/json?Query=delete")
if [ "$STATUS" != "400" ]; then
  echo "Expected HTTP 400 for case-variant blocked query, got $STATUS" >&2
  cat "$TMP_DIR/body2" >&2
  exit 1
fi
jq -e '.error.code == 400' "$TMP_DIR/body2" >/dev/null

echo "3. Testing RegularExpressionProtection allows safe query parameter..."
STATUS=$(curl -sS -o "$TMP_DIR/body3" -w "%{http_code}" "${BASE_URL}/json?query=select")
if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200 for safe query, got $STATUS" >&2
  cat "$TMP_DIR/body3" >&2
  exit 1
fi
jq -e '.firstName == "John"' "$TMP_DIR/body3" >/dev/null

echo "4. Testing non-JSON Content-Type is rejected before JSONThreatProtection..."
SIX_FIELDS='{"f1":"t1","f2":"t2","f3":"t3","f4":"t4","f5":"t5","f6":"t6"}'
STATUS=$(curl -sS -o "$TMP_DIR/body4" -w "%{http_code}" \
  -X POST "${BASE_URL}/echo" \
  -H "Content-Type: text/plain" \
  -d "$SIX_FIELDS")
if [ "$STATUS" != "415" ]; then
  echo "Expected HTTP 415 for text/plain Content-Type, got $STATUS" >&2
  cat "$TMP_DIR/body4" >&2
  exit 1
fi
jq -e '.error.code == 415' "$TMP_DIR/body4" >/dev/null

echo "5. Testing JSONThreatProtection blocks payload with more than 5 object entries..."
STATUS=$(curl -sS -o "$TMP_DIR/body5" -w "%{http_code}" \
  -X POST "${BASE_URL}/echo" \
  -H "Content-Type: application/json" \
  -d "$SIX_FIELDS")
if [ "$STATUS" != "400" ]; then
  echo "Expected HTTP 400 for 6-field JSON payload, got $STATUS" >&2
  cat "$TMP_DIR/body5" >&2
  exit 1
fi
jq -e '.error.code == 400' "$TMP_DIR/body5" >/dev/null
if grep -q "JSONTHREAT-Protection" "$TMP_DIR/body5"; then
  echo "Error response leaked internal policy name JSONTHREAT-Protection" >&2
  cat "$TMP_DIR/body5" >&2
  exit 1
fi

echo "6. Testing JSONThreatProtection allows payload with 5 object entries..."
FIVE_FIELDS='{"f1":"t1","f2":"t2","f3":"t3","f4":"t4","f5":"t5"}'
STATUS=$(curl -sS -o "$TMP_DIR/body6" -w "%{http_code}" \
  -X POST "${BASE_URL}/echo" \
  -H "Content-Type: application/json" \
  -d "$FIVE_FIELDS")
if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200 for 5-field JSON payload, got $STATUS" >&2
  cat "$TMP_DIR/body6" >&2
  exit 1
fi
jq -e '.body | fromjson | .f1 == "t1" and .f5 == "t5"' "$TMP_DIR/body6" >/dev/null

echo "All threat-protection smoke tests passed."
