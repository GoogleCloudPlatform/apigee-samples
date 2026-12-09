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

for cmd in curl awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

HOST="${APIGEE_HOST#https://}"
HOST="${HOST#http://}"
URL="https://${HOST%/}/v1/samples/traffic-mirror/get"

BODY_FILE=$(mktemp)
trap 'rm -f "$BODY_FILE"' EXIT

echo "1. Verifying example proxy responds with HTTP 200..."
STATUS=$(curl -sS --max-time 10 -o "$BODY_FILE" -w "%{http_code}" -H "Content-Type: application/json" "$URL")
if [ "$STATUS" != "200" ]; then
  echo "FAIL [basic-request]: expected HTTP 200, got HTTP $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "2. Verifying response is non-blocking (< 1.5s despite 2s mirror delay)..."
METRICS=$(LC_ALL=C curl -sS --max-time 10 -o "$BODY_FILE" -w "%{http_code} %{time_total}" -H "Content-Type: application/json" "$URL")
STATUS="${METRICS%% *}"
DURATION="${METRICS#* }"
if [ "$STATUS" != "200" ]; then
  echo "FAIL [non-blocking]: expected HTTP 200, got HTTP $STATUS" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if [[ ! "$DURATION" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
  echo "FAIL [non-blocking]: invalid duration value: '$DURATION'" >&2
  exit 1
fi
if ! LC_ALL=C awk -v d="$DURATION" 'BEGIN { exit !(d < 1.5) }'; then
  echo "FAIL [non-blocking]: response took ${DURATION}s (>= 1.5s), suggesting blocking on mirror request" >&2
  exit 1
fi
echo "Response completed in ${DURATION}s (non-blocking confirmed)."

echo "All traffic-mirroring-sharedflow smoke tests passed."
