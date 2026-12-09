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
CF_SA_NAME="${CF_SA_NAME:-cf-apigee-sample-sa-1}"
CF_SA_EMAIL="${CF_SA_NAME}@${CLOUD_FUNCTIONS_PROJECT}.iam.gserviceaccount.com"
PROXY_SA_NAME="${PROXY_SA_NAME:-proxy-apigee-sample-sa-1}"
PROXY_SA_EMAIL="${PROXY_SA_NAME}@${APIGEE_PROJECT}.iam.gserviceaccount.com"

REQUIRED_SVCS=(
  artifactregistry.googleapis.com
  iam.googleapis.com
  cloudfunctions.googleapis.com
  run.googleapis.com
  cloudbuild.googleapis.com
  logging.googleapis.com
)
ENABLED_SVCS=$(gcloud services list --enabled --project="$CLOUD_FUNCTIONS_PROJECT" --format="value(config.name)")
MISSING_SVCS=()
for svc in "${REQUIRED_SVCS[@]}"; do
  if ! printf '%s\n' "$ENABLED_SVCS" | grep -Fxq "$svc"; then
    MISSING_SVCS+=("$svc")
  fi
done
if [ "${#MISSING_SVCS[@]}" -gt 0 ]; then
  echo "Enabling required APIs in $CLOUD_FUNCTIONS_PROJECT: ${MISSING_SVCS[*]}..."
  gcloud services enable "${MISSING_SVCS[@]}" --project="$CLOUD_FUNCTIONS_PROJECT"
fi

if ! gcloud iam service-accounts describe "$CF_SA_EMAIL" --project="$CLOUD_FUNCTIONS_PROJECT" >/dev/null 2>&1; then
  echo "Creating Cloud Function service account $CF_SA_EMAIL..."
  gcloud iam service-accounts create "$CF_SA_NAME" \
    --display-name="Apigee Sample Cloud Function Runtime SA" \
    --project="$CLOUD_FUNCTIONS_PROJECT"
else
  echo "Reusing existing Cloud Function service account $CF_SA_EMAIL..."
fi

if ! gcloud iam service-accounts describe "$PROXY_SA_EMAIL" --project="$APIGEE_PROJECT" >/dev/null 2>&1; then
  echo "Creating Apigee proxy service account $PROXY_SA_EMAIL..."
  gcloud iam service-accounts create "$PROXY_SA_NAME" \
    --display-name="Apigee Sample Cloud Function Invoker SA" \
    --project="$APIGEE_PROJECT"
else
  echo "Reusing existing Apigee proxy service account $PROXY_SA_EMAIL..."
fi

echo "Deploying private Cloud Function (2nd gen) $CLOUD_FUNCTION_NAME in $CLOUD_FUNCTIONS_REGION..."
CF_DEPLOYED=false
attempts=0
while ((attempts < 6)); do
  if gcloud functions deploy "$CLOUD_FUNCTION_NAME" \
    --gen2 \
    --project="$CLOUD_FUNCTIONS_PROJECT" \
    --runtime=nodejs22 \
    --region="$CLOUD_FUNCTIONS_REGION" \
    --source="$SCRIPT_DIR/app" \
    --no-allow-unauthenticated \
    --service-account="$CF_SA_EMAIL" \
    --entry-point=hello-sample \
    --trigger-http \
    --quiet; then
    CF_DEPLOYED=true
    break
  fi
  echo "Retrying Cloud Function deploy after service account propagation..."
  sleep 10
  attempts=$((attempts + 1))
done
if [ "$CF_DEPLOYED" != "true" ]; then
  echo "Failed to deploy Cloud Function $CLOUD_FUNCTION_NAME." >&2
  exit 1
fi

echo "Granting invoker permission on $CLOUD_FUNCTION_NAME to $PROXY_SA_EMAIL..."
IAM_BOUND=false
attempts=0
while ((attempts < 12)); do
  if gcloud functions add-invoker-policy-binding "$CLOUD_FUNCTION_NAME" \
    --member="serviceAccount:${PROXY_SA_EMAIL}" \
    --region="$CLOUD_FUNCTIONS_REGION" \
    --project="$CLOUD_FUNCTIONS_PROJECT" \
    --quiet >/dev/null 2>&1; then
    IAM_BOUND=true
    break
  fi
  echo "Waiting for service account propagation before retrying invoker binding..."
  sleep 5
  attempts=$((attempts + 1))
done
if [ "$IAM_BOUND" != "true" ]; then
  echo "Failed to bind invoker role for $PROXY_SA_EMAIL on $CLOUD_FUNCTION_NAME." >&2
  exit 1
fi

PROXY_SA_NAME="$PROXY_SA_NAME" "$SCRIPT_DIR/import-and-deploy-proxy.sh"
