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

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/composite-api"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "1. Testing composite geocoding and weather lookup for Chicago..."
STATUS=$(curl -sS -o "$TMP_DIR/body1" -w "%{http_code}" "${BASE_URL}/temperature?near=Chicago")
if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200 for near=Chicago, got $STATUS" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi
if ! jq -e '(.latitude | type == "number") and (.longitude | type == "number") and (.current.temperature | type == "number")' "$TMP_DIR/body1" >/dev/null; then
  echo "Unexpected JSON payload for near=Chicago:" >&2
  cat "$TMP_DIR/body1" >&2
  exit 1
fi

echo "2. Testing missing near query parameter returns HTTP 400..."
STATUS=$(curl -sS -o "$TMP_DIR/body2" -w "%{http_code}" "${BASE_URL}/temperature")
if [ "$STATUS" != "400" ]; then
  echo "Expected HTTP 400 for missing near parameter, got $STATUS" >&2
  cat "$TMP_DIR/body2" >&2
  exit 1
fi
if ! jq -e '.error.code == 400' "$TMP_DIR/body2" >/dev/null; then
  echo "Unexpected JSON error payload for missing near parameter:" >&2
  cat "$TMP_DIR/body2" >&2
  exit 1
fi

echo "3. Testing unknown location returns HTTP 404..."
STATUS=$(curl -sS -o "$TMP_DIR/body3" -w "%{http_code}" "${BASE_URL}/temperature?near=zzzznotarealplace99999")
if [ "$STATUS" != "404" ]; then
  echo "Expected HTTP 404 for unknown location, got $STATUS" >&2
  cat "$TMP_DIR/body3" >&2
  exit 1
fi
if ! jq -e '.error.code == 404' "$TMP_DIR/body3" >/dev/null; then
  echo "Unexpected JSON error payload for unknown location:" >&2
  cat "$TMP_DIR/body3" >&2
  exit 1
fi

echo "All composite-api smoke tests passed."
