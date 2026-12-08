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

if [ -z "${PROJECT:-}" ]; then
  echo "No PROJECT variable set" >&2
  exit 1
fi

if [ -z "${APIGEE_ENV:-}" ]; then
  echo "No APIGEE_ENV variable set" >&2
  exit 1
fi

if [ -z "${APIGEE_HOST:-}" ]; then
  echo "No APIGEE_HOST variable set" >&2
  exit 1
fi

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="spike-arrest"
TEMPLATE_PATH="$SCRIPT_DIR/template.yaml"

echo "Importing Apigee proxy $PROXY_NAME from $TEMPLATE_PATH..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --from-template="$TEMPLATE_PATH" \
  --organization="$PROJECT" \
  --format="value(revision)")

if [ -z "$REV" ]; then
  echo "Failed to import proxy $PROXY_NAME from template." >&2
  exit 1
fi

echo "Deploying $PROXY_NAME revision $REV to environment $APIGEE_ENV..."
gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to become READY..."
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
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV deployment to become READY (last state: ${STATE:-unknown})." >&2
  exit 1
fi

export PROXY_URL="$APIGEE_HOST/v1/samples/spike-arrest"

echo "Running smoke tests..."
"$SCRIPT_DIR/test/smoke.sh"

echo ""
echo "All the Apigee artifacts are successfully deployed!"
echo ""
echo "Your Proxy URL is: https://$PROXY_URL"
echo ""
echo "-----------------------------"
echo ""
echo "To test the spike arrest, make multiple rapid requests:"
echo ""
echo "for i in {1..15}; do curl -i https://$PROXY_URL; sleep 0.5; done"
echo ""
