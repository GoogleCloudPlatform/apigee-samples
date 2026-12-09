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

PROXY_URL="https://${APIGEE_HOST%/}/v1/samples/cloud-run-sample"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

if [ -n "${CLOUD_RUN_URL:-}" ]; then
  echo "1. Verifying direct unauthenticated call to Cloud Run is rejected (HTTP 403)..."
  DIRECT_STATUS=$(curl -sS -o "$TMP_DIR/direct" -w "%{http_code}" "$CLOUD_RUN_URL")
  if [ "$DIRECT_STATUS" != "403" ] && [ "$DIRECT_STATUS" != "401" ]; then
    echo "Expected HTTP 401 or 403 for unauthenticated Cloud Run request, got $DIRECT_STATUS" >&2
    cat "$TMP_DIR/direct" >&2
    exit 1
  fi
fi

echo "Testing authenticated Apigee proxy call to Cloud Run at $PROXY_URL..."
STATUS=""
attempts=0
while ((attempts < 12)); do
  STATUS=$(curl -sS -o "$TMP_DIR/body" -w "%{http_code}" "$PROXY_URL")
  if [ "$STATUS" = "200" ]; then
    break
  fi
  if [ "$STATUS" != "403" ]; then
    break
  fi
  echo "Received HTTP 403 (waiting for Cloud Run IAM propagation)..."
  sleep 5
  attempts=$((attempts + 1))
done

if [ "$STATUS" != "200" ]; then
  echo "Expected HTTP 200 from $PROXY_URL, got $STATUS" >&2
  cat "$TMP_DIR/body" >&2
  exit 1
fi

BODY=$(cat "$TMP_DIR/body")
if [ "$BODY" != "Mocktarget Service" ]; then
  echo "Expected body 'Mocktarget Service', got '$BODY'" >&2
  exit 1
fi

echo "All cloud-run smoke tests passed."
