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

if [ -z "${RUNTIME_HOST_ALIAS:-}" ]; then
  echo "No RUNTIME_HOST_ALIAS variable set" >&2
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "Required command not found: curl" >&2
  exit 1
fi

HOST="${RUNTIME_HOST_ALIAS#https://}"
HOST="${HOST#http://}"
HOST="${HOST%/}"
URL="https://${HOST}/healthz/ingress"

BODY_FILE=$(mktemp)
ERR_FILE=$(mktemp)
trap 'rm -f "$BODY_FILE" "$ERR_FILE"' EXIT

echo "Verifying Apigee ingress healthcheck at $URL..."
OK=false
STATUS="000"
attempts=0
while ((attempts < 12)); do
  STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -H "User-Agent: GoogleHC" "$URL" 2>"$ERR_FILE" || true)
  STATUS="${STATUS:-000}"
  if [ "$STATUS" = "200" ] && grep -q "Apigee Ingress is healthy" "$BODY_FILE"; then
    OK=true
    break
  fi
  echo "Waiting for TLS/ingress readiness (HTTP $STATUS)..."
  sleep 5
  attempts=$((attempts + 1))
done

if [ "$OK" != "true" ]; then
  echo "FAIL [healthcheck]: expected HTTP 200 with 'Apigee Ingress is healthy', got HTTP $STATUS" >&2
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

echo "All exposing-to-internet smoke tests passed."
