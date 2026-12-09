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

if [ -z "${PROXY_URL:-}" ]; then
  if [ -z "${APIGEE_HOST:-}" ]; then
    echo "No PROXY_URL or APIGEE_HOST variable set" >&2
    exit 1
  fi
  PROXY_URL="${APIGEE_HOST%/}/v1/samples/java-callout"
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "Required command not found: curl" >&2
  exit 1
fi

BASE_URL="${PROXY_URL#https://}"
BASE_URL="${BASE_URL#http://}"
BASE_URL="https://${BASE_URL%/}"

BODY_FILE=$(mktemp)
trap 'rm -f "$BODY_FILE"' EXIT

assert_hello() {
  local label="$1"
  local url="$2"
  local status
  status=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$url")
  if [ "$status" != "200" ]; then
    echo "FAIL [$label]: expected HTTP 200, got HTTP $status" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
  if ! grep -Fq "Hello, World!" "$BODY_FILE"; then
    echo "FAIL [$label]: expected response body to contain 'Hello, World!'" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
}

echo "1. Verifying GET / returns Hello, World!..."
assert_hello "root" "${BASE_URL}/"

echo "2. Verifying GET /java-hello returns Hello, World!..."
assert_hello "java-hello" "${BASE_URL}/java-hello"

echo "All java-callout smoke tests passed."
