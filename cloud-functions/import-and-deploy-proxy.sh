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

for var in APIGEE_PROJECT APIGEE_ENV APIGEE_HOST CLOUD_FUNCTIONS_REGION CLOUD_FUNCTIONS_PROJECT CLOUD_FUNCTION_NAME; do
  if [ -z "${!var:-}" ]; then
    echo "You must set environment variable: $var" >&2
    exit 1
  fi
done

for cmd in gcloud curl jq awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="cloud-function-http-trigger"
PROXY_SA_NAME="${PROXY_SA_NAME:-proxy-apigee-sample-sa-1}"
PROXY_SA_EMAIL="${PROXY_SA_NAME}@${APIGEE_PROJECT}.iam.gserviceaccount.com"

CF_URL=$(gcloud functions describe "$CLOUD_FUNCTION_NAME" \
  --gen2 \
  --region="$CLOUD_FUNCTIONS_REGION" \
  --project="$CLOUD_FUNCTIONS_PROJECT" \
  --format="value(serviceConfig.uri)")

if [ -z "$CF_URL" ]; then
  echo "Failed to resolve URL for Cloud Function $CLOUD_FUNCTION_NAME in $CLOUD_FUNCTIONS_REGION." >&2
  exit 1
fi

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/features"
cp "$SCRIPT_DIR/template.yaml" "$TMP_DIR/template.yaml"
awk -v target_url="$CF_URL" '
  { sub(/\r$/, "") }
  /^[[:space:]]*default:[[:space:]]*TARGET_URL_TO_SET[[:space:]]*$/ {
    sub(/TARGET_URL_TO_SET/, target_url)
  }
  { print }
' "$SCRIPT_DIR/features/cloud-functions.yaml" >"$TMP_DIR/features/cloud-functions.yaml"

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$APIGEE_PROJECT" \
  --from-template="$TMP_DIR/template.yaml" \
  --format="value(revision)")

gcloud beta apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$APIGEE_PROJECT" \
  --service-account="$PROXY_SA_EMAIL" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to reach READY state..."
READY=false
attempts=0
while ((attempts < 60)); do
  STATE=$(gcloud apigee deployments describe "$REV" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$APIGEE_PROJECT" \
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

CF_URL="$CF_URL" "$SCRIPT_DIR/test/smoke.sh"

echo " "
echo "The proxy is deployed!"
echo "Test it with:"
echo "curl -i \"https://${APIGEE_HOST%/}/v1/samples/cloud-function-http-trigger/hello-sample\""
