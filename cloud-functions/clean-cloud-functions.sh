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

for var in APIGEE_PROJECT CLOUD_FUNCTIONS_REGION CLOUD_FUNCTIONS_PROJECT CLOUD_FUNCTION_NAME; do
  if [ -z "${!var:-}" ]; then
    echo "You must set environment variable: $var" >&2
    exit 1
  fi
done

if ! command -v gcloud >/dev/null 2>&1; then
  echo "Required command not found: gcloud" >&2
  exit 1
fi

PROXY_NAME="cloud-function-http-trigger"
PROXY_SA_NAME="${PROXY_SA_NAME:-proxy-apigee-sample-sa-1}"
PROXY_SA_EMAIL="${PROXY_SA_NAME}@${APIGEE_PROJECT}.iam.gserviceaccount.com"
CF_SA_NAME="${CF_SA_NAME:-cf-apigee-sample-sa-1}"
CF_SA_EMAIL="${CF_SA_NAME}@${CLOUD_FUNCTIONS_PROJECT}.iam.gserviceaccount.com"

delete_service_account() {
  local sa_email="$1"
  local project="$2"
  if gcloud iam service-accounts describe "$sa_email" --project="$project" >/dev/null 2>&1; then
    echo "Deleting service account $sa_email..."
    gcloud iam service-accounts delete "$sa_email" --project="$project" --quiet
  else
    echo "Service account $sa_email does not exist."
  fi
}

if gcloud apigee apis describe "$PROXY_NAME" --organization="$APIGEE_PROJECT" >/dev/null 2>&1; then
  echo "Checking active deployments for $PROXY_NAME..."
  DEPLOYMENTS=$(gcloud apigee deployments list \
    --api="$PROXY_NAME" \
    --organization="$APIGEE_PROJECT" \
    --format="csv[no-heading](environment,revision)" 2>/dev/null || true)
  if [ -n "$DEPLOYMENTS" ]; then
    while IFS=, read -r env rev; do
      if [ -n "$env" ] && [ -n "$rev" ]; then
        echo "Undeploying $PROXY_NAME revision $rev from environment $env..."
        gcloud apigee apis undeploy "$rev" \
          --api="$PROXY_NAME" \
          --environment="$env" \
          --organization="$APIGEE_PROJECT"
      fi
    done <<<"$DEPLOYMENTS"
  fi
  echo "Deleting proxy $PROXY_NAME..."
  gcloud apigee apis delete "$PROXY_NAME" --organization="$APIGEE_PROJECT" --quiet
else
  echo "Proxy $PROXY_NAME does not exist."
fi

delete_service_account "$PROXY_SA_EMAIL" "$APIGEE_PROJECT"

if gcloud functions describe "$CLOUD_FUNCTION_NAME" --gen2 --region="$CLOUD_FUNCTIONS_REGION" --project="$CLOUD_FUNCTIONS_PROJECT" >/dev/null 2>&1; then
  echo "Deleting Cloud Function $CLOUD_FUNCTION_NAME..."
  gcloud functions delete "$CLOUD_FUNCTION_NAME" \
    --gen2 \
    --region="$CLOUD_FUNCTIONS_REGION" \
    --project="$CLOUD_FUNCTIONS_PROJECT" \
    --quiet
else
  echo "Cloud Function $CLOUD_FUNCTION_NAME does not exist."
fi

delete_service_account "$CF_SA_EMAIL" "$CLOUD_FUNCTIONS_PROJECT"

echo "All artifacts for cloud-functions have been removed."
