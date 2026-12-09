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
  PROXY_URL="${APIGEE_HOST%/}/v1/samples/websockets"
fi

if [ -z "${CLIENT_ID:-}" ]; then
  echo "No CLIENT_ID variable set" >&2
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "Required command not found: curl" >&2
  exit 1
fi

BASE_URL="${PROXY_URL#https://}"
BASE_URL="${BASE_URL#http://}"
BASE_URL="${BASE_URL#wss://}"
BASE_URL="${BASE_URL#ws://}"
BASE_URL="https://${BASE_URL%/}"

BODY_FILE=$(mktemp)
trap 'rm -f "$BODY_FILE"' EXIT

echo "1. Verifying missing API key is rejected with HTTP 401..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "${BASE_URL}/")
if [ "$STATUS" != "401" ]; then
  echo "FAIL [missing-apikey]: expected HTTP 401, got HTTP $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "2. Verifying plain HTTP request with valid API key returns HTTP 426 Upgrade Required..."
STATUS=$(curl -sS --get --data-urlencode "apikey=$CLIENT_ID" -o "$BODY_FILE" -w "%{http_code}" "${BASE_URL}/")
if [ "$STATUS" != "426" ]; then
  echo "FAIL [upgrade-required]: expected HTTP 426, got HTTP $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if ! grep -Eq 'Upgrade[[:space:]]+Required' "$BODY_FILE"; then
  echo "FAIL [upgrade-required]: expected response body to contain 'Upgrade Required'" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "All websockets smoke tests passed."
