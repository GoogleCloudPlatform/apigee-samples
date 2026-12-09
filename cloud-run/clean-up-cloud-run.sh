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

for var in PROJECT CLOUD_RUN_REGION; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

if ! command -v gcloud >/dev/null 2>&1; then
  echo "Required command not found: gcloud" >&2
  exit 1
fi

PROXY_NAME="sample-cloud-run"
CLOUD_RUN_SERVICE="${CLOUD_RUN_SERVICE:-mock-target}"
SA_NAME="${SA_NAME:-run-mock-target-sa}"
SA_EMAIL="${SA_NAME}@${PROJECT}.iam.gserviceaccount.com"

gcloud config set project "$PROJECT"

if gcloud apigee apis describe "$PROXY_NAME" --organization="$PROJECT" >/dev/null 2>&1; then
  echo "Checking active deployments for $PROXY_NAME..."
  DEPLOYMENTS=$(gcloud apigee deployments list \
    --api="$PROXY_NAME" \
    --organization="$PROJECT" \
    --format="csv[no-heading](environment,revision)" 2>/dev/null || true)
  if [ -n "$DEPLOYMENTS" ]; then
    while IFS=, read -r env rev; do
      if [ -n "$env" ] && [ -n "$rev" ]; then
        echo "Undeploying $PROXY_NAME revision $rev from environment $env..."
        gcloud apigee apis undeploy "$rev" \
          --api="$PROXY_NAME" \
          --environment="$env" \
          --organization="$PROJECT"
      fi
    done <<<"$DEPLOYMENTS"
  fi
  echo "Deleting proxy $PROXY_NAME..."
  gcloud apigee apis delete "$PROXY_NAME" --organization="$PROJECT" --quiet
else
  echo "Proxy $PROXY_NAME does not exist."
fi

if gcloud run services describe "$CLOUD_RUN_SERVICE" --region="$CLOUD_RUN_REGION" --project="$PROJECT" >/dev/null 2>&1; then
  echo "Deleting Cloud Run service $CLOUD_RUN_SERVICE in $CLOUD_RUN_REGION..."
  gcloud run services delete "$CLOUD_RUN_SERVICE" \
    --region="$CLOUD_RUN_REGION" \
    --project="$PROJECT" \
    --quiet
else
  echo "Cloud Run service $CLOUD_RUN_SERVICE does not exist."
fi

if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT" >/dev/null 2>&1; then
  echo "Deleting service account $SA_EMAIL..."
  gcloud iam service-accounts delete "$SA_EMAIL" \
    --project="$PROJECT" \
    --quiet
else
  echo "Service account $SA_EMAIL does not exist."
fi

echo "Cleanup complete!"
