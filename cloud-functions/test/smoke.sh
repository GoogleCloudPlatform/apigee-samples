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

for cmd in curl jq awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/cloud-function-http-trigger"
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

if [ -n "${CF_URL:-}" ]; then
  echo "1. Verifying direct unauthenticated call to Cloud Function is rejected..."
  DIRECT_STATUS=$(curl -sS -o "$TMP_DIR/direct" -w "%{http_code}" "${CF_URL%/}/hello-sample")
  if [ "$DIRECT_STATUS" != "403" ] && [ "$DIRECT_STATUS" != "401" ]; then
    echo "Expected HTTP 401 or 403 for unauthenticated Cloud Function request, got $DIRECT_STATUS" >&2
    cat "$TMP_DIR/direct" >&2
    exit 1
  fi
fi

echo "2. Testing authenticated Apigee proxy call to GET /hello-sample..."
STATUS=""
attempts=0
while ((attempts < 12)); do
  STATUS=$(curl -sS -D "$TMP_DIR/headers1" -o "$TMP_DIR/body1" -w "%{http_code}" "${BASE_URL}/hello-sample")
  if [ "$STATUS" = "200" ]; then
    break
  fi
  if [ "$STATUS" != "403" ]; then
    break
  fi
  echo "Received HTTP 403 (waiting for Cloud Function IAM propagation)..."
  sleep 5
  attempts=$((attempts + 1))
done

if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200 from ${BASE_URL}/hello-sample, got $STATUS" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi

if ! grep -q "Hello, World!" "$TMP_DIR/body1"; then
  echo "Expected 'Hello, World!' in response body, got:" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi

PROXY_HDR=$(header_value "$TMP_DIR/headers1" "apiproxy")
if [[ "$PROXY_HDR" != cloud-function-http-trigger\ r* ]]; then
  echo "Unexpected apiproxy header: '$PROXY_HDR'" >&2
  cat "$TMP_DIR/headers1" >&2
  exit 1
fi

echo "3. Testing unknown path returns HTTP 404 JSON fault with apiproxy header..."
STATUS=$(curl -sS -D "$TMP_DIR/headers2" -o "$TMP_DIR/body2" -w "%{http_code}" "${BASE_URL}/unknown")
if [ "$STATUS" != "404" ]; then
  echo "Expected HTTP 404 for unknown path, got $STATUS" >&2
  cat "$TMP_DIR/body2" >&2
  exit 1
fi

if ! jq -e '.error.code == 404.01' "$TMP_DIR/body2" >/dev/null; then
  echo "Unexpected JSON error payload for unknown path:" >&2
  cat "$TMP_DIR/body2" >&2
  exit 1
fi

FAULT_PROXY_HDR=$(header_value "$TMP_DIR/headers2" "apiproxy")
if [[ "$FAULT_PROXY_HDR" != cloud-function-http-trigger\ r* ]]; then
  echo "Missing apiproxy header on 404 fault response: '$FAULT_PROXY_HDR'" >&2
  cat "$TMP_DIR/headers2" >&2
  exit 1
fi

echo "All cloud-functions smoke tests passed."
