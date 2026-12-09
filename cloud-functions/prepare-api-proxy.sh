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

if ! command -v gcloud >/dev/null 2>&1; then
  echo "Required command not found: gcloud" >&2
  exit 1
fi

CF_URL=$(gcloud functions describe "$CLOUD_FUNCTION_NAME" \
  --gen2 \
  --region="$CLOUD_FUNCTIONS_REGION" \
  --project="$CLOUD_FUNCTIONS_PROJECT" \
  --format="value(serviceConfig.uri)")

if [ -z "$CF_URL" ]; then
  echo "Failed to resolve URL for Cloud Function $CLOUD_FUNCTION_NAME in $CLOUD_FUNCTIONS_REGION." >&2
  exit 1
fi

echo "Resolved Cloud Function URL: $CF_URL"
echo "Preliminary setup is complete. Run ./import-and-deploy-proxy.sh to stage and deploy the Apigee Feature Template."
