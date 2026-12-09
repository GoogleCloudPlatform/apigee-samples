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

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/property-set"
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

echo "1. Testing PropertySet JSON payload, response headers, and loopback header isolation..."
STATUS=$(curl -sS -D "$TMP_DIR/headers" -o "$TMP_DIR/body" -w "%{http_code}" \
  -H "X-Client-Secret: should-not-reflect" \
  "$BASE_URL")
if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200, got $STATUS" >&2
  cat "$TMP_DIR/body" >&2
  exit 1
fi

if ! jq -e '.foo == "bar" and .message == "This is a basic message."' "$TMP_DIR/body" >/dev/null; then
  echo "Unexpected JSON payload from property-set proxy:" >&2
  cat "$TMP_DIR/body" >&2
  exit 1
fi

X_BAZ=$(header_value "$TMP_DIR/headers" "x-baz")
X_NOTE=$(header_value "$TMP_DIR/headers" "x-note")
REFLECTED=$(header_value "$TMP_DIR/headers" "x-client-secret")

if [ "$X_BAZ" != "biff" ] || [ "$X_NOTE" != "This is an important message." ]; then
  echo "Unexpected PropertySet headers: x-baz='$X_BAZ', x-note='$X_NOTE'" >&2
  cat "$TMP_DIR/headers" >&2
  exit 1
fi

if [ -n "$REFLECTED" ]; then
  echo "Loopback response reflected inbound request header X-Client-Secret" >&2
  cat "$TMP_DIR/headers" >&2
  exit 1
fi

echo "All property-set smoke tests passed."
