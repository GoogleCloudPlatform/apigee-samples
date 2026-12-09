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

if ! command -v curl >/dev/null 2>&1; then
  echo "Required command not found: curl" >&2
  exit 1
fi

HOST="${APIGEE_HOST#https://}"
HOST="${HOST#http://}"
URL="https://${HOST%/}/v1/samples/hello-cicd-yaml"

HDR_FILE=$(mktemp)
BODY_FILE=$(mktemp)
ERR_FILE=$(mktemp)
trap 'rm -f "$HDR_FILE" "$BODY_FILE" "$ERR_FILE"' EXIT

echo "1. Verifying $URL returns HTTP 200 with JSON response and security headers..."
STATUS=$(curl -sS --max-time 15 -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" "$URL" 2>"$ERR_FILE" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "200" ]; then
  echo "FAIL [hello-cicd-yaml]: expected HTTP 200, got HTTP $STATUS" >&2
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

if ! grep -qi '^content-type:[[:space:]]*application/json' "$HDR_FILE"; then
  echo "FAIL [hello-cicd-yaml]: expected Content-Type: application/json" >&2
  cat "$HDR_FILE" >&2
  exit 1
fi

if command -v jq >/dev/null 2>&1; then
  if ! jq -e 'type == "object" and length > 0' "$BODY_FILE" >/dev/null 2>&1; then
    echo "FAIL [hello-cicd-yaml]: response was not a non-empty JSON object" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
elif ! grep -q '{' "$BODY_FILE" || ! grep -q '}' "$BODY_FILE"; then
  echo "FAIL [hello-cicd-yaml]: expected JSON object response body" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

if ! grep -qi '^x-content-type-options:[[:space:]]*nosniff' "$HDR_FILE"; then
  echo "FAIL [hello-cicd-yaml]: missing X-Content-Type-Options: nosniff header" >&2
  cat "$HDR_FILE" >&2
  exit 1
fi

if ! grep -qi '^cache-control:[[:space:]]*no-store' "$HDR_FILE"; then
  echo "FAIL [hello-cicd-yaml]: missing Cache-Control: no-store header" >&2
  cat "$HDR_FILE" >&2
  exit 1
fi

echo "All deploy-apigee-proxy-yaml smoke tests passed."
