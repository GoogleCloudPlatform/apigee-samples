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

for var in PROJECT APIGEE_ENV APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="threat-protection"

gcloud config set project "$PROJECT"

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$PROJECT" \
  --from-template="$SCRIPT_DIR/template.yaml" \
  --format="value(revision)")

gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to reach READY state..."
READY=false
attempts=0
while ((attempts < 60)); do
  STATE=$(gcloud apigee deployments describe "$REV" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT" \
    --format="value(state)" 2>/dev/null || true)
  if [ "$STATE" = "READY" ]; then
    READY=true
    break
  elif [ "$STATE" = "ERROR" ] || [ "$STATE" = "FAILED" ]; then
    echo "Deployment of $PROXY_NAME revision $REV failed with state: $STATE." >&2
    exit 1
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV to become READY." >&2
  exit 1
fi

"$SCRIPT_DIR/test/smoke.sh"

PROXY_URL="https://${APIGEE_HOST%/}/v1/samples/threat-protection"
echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Your Proxy URL is: $PROXY_URL"
echo "-----------------------------"
echo " "
echo "To test the API Proxy:"
echo " "
echo "curl -i \"${PROXY_URL}/json?query=delete\""
echo "curl -i \"${PROXY_URL}/json?query=select\""
echo "curl -i -X POST \"${PROXY_URL}/echo\" -H 'Content-Type: text/plain' -d '{\"field1\":\"test_value1\",\"field2\":\"test_value2\",\"field3\":\"test_value3\",\"field4\":\"test_value4\",\"field5\":\"test_value5\",\"field6\":\"test_value6\"}'"
echo "curl -i -X POST \"${PROXY_URL}/echo\" -H 'Content-Type: application/json' -d '{\"field1\":\"test_value1\",\"field2\":\"test_value2\",\"field3\":\"test_value3\",\"field4\":\"test_value4\",\"field5\":\"test_value5\",\"field6\":\"test_value6\"}'"
echo "curl -i -X POST \"${PROXY_URL}/echo\" -H 'Content-Type: application/json' -d '{\"field1\":\"test_value1\",\"field2\":\"test_value2\",\"field3\":\"test_value3\",\"field4\":\"test_value4\",\"field5\":\"test_value5\"}'"
