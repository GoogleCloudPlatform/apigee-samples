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
  val="${!var:-}"
  if [ -z "$val" ] || [[ "$val" == \<*\> ]]; then
    echo "Error: Please configure $var in env.sh with your actual value before running." >&2
    exit 1
  fi
done

if ! command -v gcloud >/dev/null 2>&1; then
  echo "Required command not found: gcloud" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="sample-hello-cicd-yaml"
TARGET_URL="${TARGET_URL:-https://mocktarget.apigee.net/json}"

gcloud config set project "$PROJECT"

echo "Checking Cloud Build API..."
if ! gcloud services list --enabled --project="$PROJECT" --filter="config.name:cloudbuild.googleapis.com" --format="value(config.name)" | grep -Fxq "cloudbuild.googleapis.com"; then
  echo "Enabling cloudbuild.googleapis.com..."
  gcloud services enable cloudbuild.googleapis.com --project="$PROJECT"
fi

echo "Submitting Cloud Build pipeline for $PROXY_NAME..."
gcloud builds submit \
  --project="$PROJECT" \
  --config="$SCRIPT_DIR/cloudbuild.yaml" \
  --substitutions="_APIGEE_ENV=${APIGEE_ENV},_APIGEE_HOST=${APIGEE_HOST},_PROXY_NAME=${PROXY_NAME},_TARGET_URL=${TARGET_URL}" \
  "$SCRIPT_DIR"

HOST="${APIGEE_HOST#https://}"
HOST="${HOST#http://}"

echo " "
echo "Cloud Build deployment complete!"
echo "  Proxy URL:         https://${HOST%/}/v1/samples/hello-cicd-yaml"
echo "  Apigee Debug UI:   https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT}"
echo "  Apigee Develop UI: https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/develop?project=${PROJECT}"
echo " "
echo "Test the deployed proxy:"
echo "curl -i https://${HOST%/}/v1/samples/hello-cicd-yaml"
echo " "
