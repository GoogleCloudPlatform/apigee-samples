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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ -z "${PROXY_URL:-}" ]; then
  if [ -z "${APIGEE_HOST:-}" ]; then
    echo "No PROXY_URL or APIGEE_HOST variable set" >&2
    exit 1
  fi
  PROXY_URL="${APIGEE_HOST%/}/v1/samples/grpc-web"
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "Required command not found: curl" >&2
  exit 1
fi

BODY_FILE=$(mktemp)
ERR_FILE=$(mktemp)
RAW_FILE=$(mktemp)
trap 'rm -f "$BODY_FILE" "$ERR_FILE" "$RAW_FILE"' EXIT

encode_hello_request() {
  local data="$1"
  local proto_file="$SCRIPT_DIR/../app/pkg/grpc/greeter.proto"
  printf '%s\n' "$data" | protoc --encode=helloworld.HelloRequest -I "$(dirname "$proto_file")" "$proto_file" >"$RAW_FILE"
  local data_len
  data_len=$(wc -c <"$RAW_FILE" | tr -d '[:space:]')
  {
    printf "%.2x%.8x" 0 "$data_len" | xxd -r -p
    cat "$RAW_FILE"
  } | base64 | tr -d '\n\r'
}

if [ -z "${PAYLOAD_1:-}" ] || [ -z "${PAYLOAD_2:-}" ]; then
  for cmd in protoc xxd base64; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      echo "Required command not found: $cmd" >&2
      exit 1
    fi
  done
  PAYLOAD_1="${PAYLOAD_1:-$(encode_hello_request 'name: "home"')}"
  PAYLOAD_2="${PAYLOAD_2:-$(encode_hello_request 'name: "<listing onpointerrawupdate=prompt(1) style=display:block>XSS</listing>"')}"
fi

BASE_URL="${PROXY_URL#https://}"
BASE_URL="${BASE_URL#http://}"
ENDPOINT="https://${BASE_URL%/}/helloworld.Greeter/SayHello"

echo "1. Verifying clean gRPC-Web request returns HTTP 200..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST "$ENDPOINT" \
  -H "content-type: application/grpc-web-text" \
  --data-raw "$PAYLOAD_1" 2>"$ERR_FILE" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "200" ]; then
  echo "FAIL [clean-request]: expected HTTP 200, got HTTP $STATUS" >&2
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

echo "2. Verifying malicious HTML payload is blocked with HTTP 400..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" \
  -X POST "$ENDPOINT" \
  -H "content-type: application/grpc-web-text" \
  --data-raw "$PAYLOAD_2" 2>"$ERR_FILE" || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "400" ]; then
  echo "FAIL [threat-request]: expected HTTP 400, got HTTP $STATUS" >&2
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

echo "All grpc-web smoke tests passed."
