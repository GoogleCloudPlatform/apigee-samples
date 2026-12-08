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

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/basic-caching"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Running basic-caching smoke tests against $BASE_URL"

# 1. Response cache bypass header returns HTTP 200 and served-from-cache: false.
HEADERS_FILE="$TMP_DIR/bypass.headers"
BODY_FILE="$TMP_DIR/bypass.json"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  -H "x-bypass-cache: true" \
  "${BASE_URL}?q=apigeex&country=us")
if [ "$CODE" != "200" ]; then
  echo "FAIL [cache-bypass]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^served-from-cache:[[:space:]]*false' "$HEADERS_FILE"; then
  echo "FAIL [cache-bypass]: expected served-from-cache: false" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [cache-bypass]: HTTP 200 with served-from-cache: false"

# 2. Cold request with unique query populates cache (served-from-cache: false).
UNIQUE_Q="apigee-cache-$(date +%s)-$$"
HEADERS_FILE="$TMP_DIR/miss.headers"
BODY_FILE="$TMP_DIR/miss.json"
CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
  "${BASE_URL}?q=${UNIQUE_Q}&country=us")
if [ "$CODE" != "200" ]; then
  echo "FAIL [cache-miss]: expected HTTP 200, got $CODE" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -qi '^served-from-cache:[[:space:]]*false' "$HEADERS_FILE"; then
  echo "FAIL [cache-miss]: expected served-from-cache: false on first call" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
if ! jq -e '.firstName == "John"' "$BODY_FILE" >/dev/null; then
  echo "FAIL [cache-miss]: unexpected mocktarget JSON payload" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
echo "PASS [cache-miss]: HTTP 200 with served-from-cache: false and valid payload"

# 3. Repeat request serves from cache with served-from-cache: true and cached-on header.
CACHE_HIT=false
for _ in $(seq 1 5); do
  HEADERS_FILE="$TMP_DIR/hit.headers"
  BODY_FILE="$TMP_DIR/hit.json"
  CODE=$(curl -sS -D "$HEADERS_FILE" -o "$BODY_FILE" -w "%{http_code}" \
    "${BASE_URL}?q=${UNIQUE_Q}&country=us")
  if [ "$CODE" != "200" ]; then
    echo "FAIL [cache-hit]: expected HTTP 200, got $CODE" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
  if grep -qi '^served-from-cache:[[:space:]]*true' "$HEADERS_FILE" \
    && grep -qi '^cached-on:[[:space:]]*[^[:space:]]' "$HEADERS_FILE"; then
    CACHE_HIT=true
    break
  fi
  sleep 1
done
if [ "$CACHE_HIT" != "true" ]; then
  echo "FAIL [cache-hit]: expected served-from-cache: true and non-empty cached-on header" >&2
  cat "$HEADERS_FILE" >&2
  exit 1
fi
echo "PASS [cache-hit]: HTTP 200 with served-from-cache: true and cached-on timestamp"

echo "All basic-caching smoke tests passed!"
