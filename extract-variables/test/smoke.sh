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

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/extract-variables"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

header_value() {
  local file="$1"
  local name="$2"
  awk -F: -v key="$name" '
    { sub(/\r$/, "") }
    tolower($1) == tolower(key) {
      val = substr($0, index($0, ":") + 1)
      sub(/^[[:space:]]+/, "", val)
      sub(/[[:space:]]+$/, "", val)
      print val
      exit
    }
  ' "$file"
}

echo "1. Testing XML extraction, XML-to-JSON conversion, JSON extraction, and response headers..."
STATUS=$(curl -sS -D "$TMP_DIR/headers" -o "$TMP_DIR/body" -w "%{http_code}" "$BASE_URL")
if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200, got $STATUS" >&2
  cat "$TMP_DIR/body" >&2
  exit 1
fi

jq -e '.root.city == "San Jose" and .root.state == "CA" and .root.firstName == "John" and .root.lastName == "Doe"' "$TMP_DIR/body" >/dev/null

CITY=$(header_value "$TMP_DIR/headers" "mock.city")
STATE=$(header_value "$TMP_DIR/headers" "mock.state")
FIRST_NAME=$(header_value "$TMP_DIR/headers" "mock.firstName")
LAST_NAME=$(header_value "$TMP_DIR/headers" "mock.lastName")

if [ "$CITY" != "San Jose" ] || [ "$STATE" != "CA" ] || [ "$FIRST_NAME" != "John" ] || [ "$LAST_NAME" != "Doe" ]; then
  echo "Unexpected extracted headers: mock.city='$CITY', mock.state='$STATE', mock.firstName='$FIRST_NAME', mock.lastName='$LAST_NAME'" >&2
  cat "$TMP_DIR/headers" >&2
  exit 1
fi

echo "All extract-variables smoke tests passed."
