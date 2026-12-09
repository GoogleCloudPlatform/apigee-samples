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

BASE_URL="https://${APIGEE_HOST%/}/v1/samples/data-deidentification"
HDR_FILE=$(mktemp)
BODY_FILE=$(mktemp)
trap 'rm -f "$HDR_FILE" "$BODY_FILE"' EXIT

assert_status() {
  local label="$1"
  local actual="$2"
  local expected="$3"
  if [ "$actual" != "$expected" ]; then
    echo "FAIL [$label]: expected HTTP $expected, got $actual" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
}

assert_jq() {
  local label="$1"
  local expr="$2"
  if ! jq -e "$expr" "$BODY_FILE" >/dev/null 2>&1; then
    echo "FAIL [$label]: jq assertion failed: $expr" >&2
    cat "$BODY_FILE" >&2
    exit 1
  fi
}

echo "1. Verifying GET and POST to unknown resource return 404..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" "$BASE_URL/unknown-resource")
assert_status "unknown-get" "$STATUS" "404"
assert_jq "unknown-get" '.error.message == "that request was unknown"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST "$BASE_URL/unknown-resource")
assert_status "unknown-post" "$STATUS" "404"
assert_jq "unknown-post" '.error.message == "that request was unknown"'

echo "2. Verifying wrong Content-Type on /mask-xml and /mask-json returns 415..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: text/plain" -d "does-not-matter" "$BASE_URL/mask-xml")
assert_status "xml-415" "$STATUS" "415"
assert_jq "xml-415" '.error.code == "415.01"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: text/plain" -d "does-not-matter" "$BASE_URL/mask-json")
assert_status "json-415" "$STATUS" "415"
assert_jq "json-415" '.error.code == "415.02"'

echo "3. Masking email in XML (and verifying non-reflection)..."
# Newly created service accounts may take up to ~60s for DLP IAM role propagation.
STATUS="000"
attempts=0
while ((attempts < 12)); do
  STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
    -H "Content-Type: application/xml" \
    -H "X-Probe: should-not-echo" \
    -d "<root><address>someone@example.com</address></root>" \
    "$BASE_URL/mask-xml")
  if [ "$STATUS" = "200" ]; then
    break
  fi
  if [ "$STATUS" != "500" ]; then
    break
  fi
  echo "Waiting for DLP IAM propagation (got HTTP 500, retrying)..."
  sleep 5
  attempts=$((attempts + 1))
done
assert_status "xml-mask-email" "$STATUS" "200"
if ! grep -qi '^content-type:.*application/xml' "$HDR_FILE"; then
  echo "FAIL [xml-mask-email]: expected Content-Type: application/xml" >&2
  exit 1
fi
if ! grep -Fq '<address>*******@*******.com</address>' "$BODY_FILE"; then
  echo "FAIL [xml-mask-email]: expected masked email in XML response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi
if grep -qi '^x-probe:' "$HDR_FILE"; then
  echo "FAIL [xml-mask-email]: loopback response reflected inbound X-Probe header" >&2
  exit 1
fi

echo "4. Masking phone in XML (default template) vs skipping phone with ?justemail=true..."
STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/xml" \
  -d "<root><contact>434-989-1023</contact></root>" \
  "$BASE_URL/mask-xml")
assert_status "xml-mask-phone" "$STATUS" "200"
if ! grep -Fq '<contact>***-***-**23</contact>' "$BODY_FILE"; then
  echo "FAIL [xml-mask-phone]: expected masked phone in XML response" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/xml" \
  -d "<root><contact>434-989-1023</contact></root>" \
  "$BASE_URL/mask-xml?justemail=true")
assert_status "xml-justemail" "$STATUS" "200"
if grep -Fq '<contact>***-***-**23</contact>' "$BODY_FILE"; then
  echo "FAIL [xml-justemail]: phone should not be masked under justemail=true" >&2
  cat "$BODY_FILE" >&2
  exit 1
fi

echo "5. Masking email and phone in JSON (default template vs ?justemail=true)..."
STATUS=$(curl -sS -D "$HDR_FILE" -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/json" \
  -d '{ "address" : "someone@example.com" }' \
  "$BASE_URL/mask-json")
assert_status "json-mask-email" "$STATUS" "200"
if ! grep -qi '^content-type:.*application/json' "$HDR_FILE"; then
  echo "FAIL [json-mask-email]: expected Content-Type: application/json" >&2
  exit 1
fi
assert_jq "json-mask-email" '.masked.address == "*******@*******.com"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/json" \
  -d '{ "contact" : "434-989-1023" }' \
  "$BASE_URL/mask-json")
assert_status "json-mask-phone" "$STATUS" "200"
assert_jq "json-mask-phone" '.masked.contact == "***-***-**23"'

STATUS=$(curl -sS -o "$BODY_FILE" -w "%{http_code}" -X POST \
  -H "Content-Type: application/json" \
  -d '{ "contact" : "434-989-1023" }' \
  "$BASE_URL/mask-json?justemail=true")
assert_status "json-justemail" "$STATUS" "200"
assert_jq "json-justemail" '.masked.contact == "434-989-1023"'

echo "All data-deidentification smoke tests passed."
