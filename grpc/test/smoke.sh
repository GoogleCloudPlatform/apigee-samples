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

for var in PROXY_URL CLIENT_ID; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

if ! command -v curl >/dev/null 2>&1; then
  echo "Required command not found: curl" >&2
  exit 1
fi

BASE_URL="${PROXY_URL#https://}"
BASE_URL="${BASE_URL#http://}"
BASE_URL="https://${BASE_URL%/}"

BODY_FILE=$(mktemp)
ERR_FILE=$(mktemp)
trap 'rm -f "$BODY_FILE" "$ERR_FILE"' EXIT

echo "1. Verifying gRPC proxy rejects missing API key with HTTP 401..."
UNAUTH_OK=false
STATUS="000"
attempts=0
while ((attempts < 12)); do
  STATUS=$(curl -sS --http2 -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL" 2>"$ERR_FILE" || true)
  STATUS="${STATUS:-000}"
  if [ "$STATUS" = "401" ]; then
    UNAUTH_OK=true
    break
  fi
  if [ "$STATUS" != "000" ]; then
    break
  fi
  echo "Waiting for TLS/endpoint readiness..."
  sleep 5
  attempts=$((attempts + 1))
done
if [ "$UNAUTH_OK" != "true" ]; then
  echo "FAIL [missing-apikey]: expected HTTP 401, got HTTP $STATUS" >&2
  if [ -s "$ERR_FILE" ]; then
    echo "Curl error output:" >&2
    cat "$ERR_FILE" >&2
  fi
  if [ -s "$BODY_FILE" ]; then
    echo "Response body:" >&2
    cat "$BODY_FILE" >&2
  fi
  exit 1
fi

echo "2. Verifying gRPC proxy accepts valid x-apikey with HTTP 200..."
STATUS=$(curl -sS --http2 -o "$BODY_FILE" -w "%{http_code}" \
  -H "x-apikey: $CLIENT_ID" \
  "$BASE_URL" 2>"$ERR_FILE" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "200" ]; then
  echo "FAIL [grpc-authorized]: expected HTTP 200, got HTTP $STATUS" >&2
  if [ -s "$ERR_FILE" ]; then
    echo "Curl error output:" >&2
    cat "$ERR_FILE" >&2
  fi
  if [ -s "$BODY_FILE" ]; then
    echo "Response body:" >&2
    cat "$BODY_FILE" >&2
  fi
  exit 1
fi

echo "All grpc smoke tests passed."
