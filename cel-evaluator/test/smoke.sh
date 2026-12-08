#!/bin/bash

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

set -euo pipefail

if [ -z "${APIGEE_HOST:-}" ]; then
  echo "APIGEE_HOST environment variable must be set." >&2
  exit 1
fi

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

BASE_URL="https://${APIGEE_HOST}/v1/samples/cel-evaluator-example"
TMP_BODY=$(mktemp)
TMP_HEADERS=$(mktemp)
trap 'rm -f "$TMP_BODY" "$TMP_HEADERS"' EXIT

run_case() {
  local name="$1"
  local url="$2"
  local jq_expr="$3"
  shift 3

  local status=""
  local attempt
  for attempt in 1 2 3 4 5; do
    status=$(curl -sS -D "$TMP_HEADERS" -o "$TMP_BODY" -w "%{http_code}" "$@" "$url")
    if [ "$status" = "200" ]; then
      break
    fi
    sleep 2
  done

  if [ "$status" != "200" ]; then
    echo "FAIL [$name]: expected HTTP 200, got $status" >&2
    cat "$TMP_BODY" >&2
    exit 1
  fi

  if ! jq -e "$jq_expr" "$TMP_BODY" >/dev/null; then
    echo "FAIL [$name]: response did not match '$jq_expr'" >&2
    cat "$TMP_BODY" >&2
    exit 1
  fi

  if ! grep -qi '^x-content-type-options:.*nosniff' "$TMP_HEADERS"; then
    echo "FAIL [$name]: missing X-Content-Type-Options: nosniff header" >&2
    cat "$TMP_HEADERS" >&2
    exit 1
  fi

  echo "PASS [$name]"
}

run_case "default-name" \
  "$BASE_URL" \
  '.success == true and .cel_result == true and .greeting == "Hello World" and (.user_agent_from_cel | length > 0)'

run_case "custom-name" \
  "${BASE_URL}?name=ApigeeUser" \
  '.success == true and .cel_result == true and .greeting == "Hello ApigeeUser"'

run_case "json-escaped-name" \
  "${BASE_URL}?name=Alice%22Bob" \
  '.success == true and .cel_result == true and .greeting == "Hello Alice\"Bob"'

run_case "empty-user-agent" \
  "${BASE_URL}?name=ApigeeUser" \
  '.success == true and .cel_result == false and .greeting == "Hello ApigeeUser" and .user_agent_from_cel == ""' \
  -H "User-Agent:"

echo "All cel-evaluator smoke tests passed."
