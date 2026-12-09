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

for var in PROJECT APIGEE_ENV APIGEE_HOST CLOUD_RUN_REGION; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud curl awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="sample-cloud-run"
CLOUD_RUN_SERVICE="${CLOUD_RUN_SERVICE:-mock-target}"
SA_NAME="${SA_NAME:-run-mock-target-sa}"
SA_EMAIL="${SA_NAME}@${PROJECT}.iam.gserviceaccount.com"

gcloud config set project "$PROJECT"

for svc in iam.googleapis.com run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com; do
  if [ -z "$(gcloud services list --enabled --project="$PROJECT" --filter="config.name=$svc" --format="value(config.name)")" ]; then
    echo "Enabling $svc..."
    gcloud services enable "$svc" --project="$PROJECT"
  fi
done

if ! gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT" >/dev/null 2>&1; then
  echo "Creating service account $SA_EMAIL..."
  gcloud iam service-accounts create "$SA_NAME" \
    --display-name="Apigee Cloud Run Invoker Sample SA" \
    --project="$PROJECT"
else
  echo "Reusing existing service account $SA_EMAIL..."
fi

echo "Deploying private Cloud Run service $CLOUD_RUN_SERVICE in $CLOUD_RUN_REGION..."
gcloud run deploy "$CLOUD_RUN_SERVICE" \
  --source="$SCRIPT_DIR/app" \
  --region="$CLOUD_RUN_REGION" \
  --project="$PROJECT" \
  --no-allow-unauthenticated \
  --quiet

CLOUD_RUN_URL=$(gcloud run services describe "$CLOUD_RUN_SERVICE" \
  --region="$CLOUD_RUN_REGION" \
  --project="$PROJECT" \
  --format="value(status.url)")

if [ -z "$CLOUD_RUN_URL" ]; then
  echo "Failed to resolve Cloud Run service URL for $CLOUD_RUN_SERVICE." >&2
  exit 1
fi
echo "Cloud Run service URL: $CLOUD_RUN_URL"

echo "Granting roles/run.invoker on $CLOUD_RUN_SERVICE to $SA_EMAIL..."
IAM_BOUND=false
attempts=0
while ((attempts < 12)); do
  if gcloud run services add-iam-policy-binding "$CLOUD_RUN_SERVICE" \
    --region="$CLOUD_RUN_REGION" \
    --project="$PROJECT" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="roles/run.invoker" \
    --quiet >/dev/null 2>&1; then
    IAM_BOUND=true
    break
  fi
  echo "Waiting for service account propagation before retrying IAM binding..."
  sleep 5
  attempts=$((attempts + 1))
done
if [ "$IAM_BOUND" != "true" ]; then
  echo "Failed to grant roles/run.invoker to $SA_EMAIL on $CLOUD_RUN_SERVICE." >&2
  exit 1
fi

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/features"
cp "$SCRIPT_DIR/template.yaml" "$TMP_DIR/template.yaml"
awk -v target_url="$CLOUD_RUN_URL" '
  { sub(/\r$/, "") }
  /^[[:space:]]*default:[[:space:]]*TARGET_URL_TO_SET[[:space:]]*$/ {
    sub(/TARGET_URL_TO_SET/, target_url)
  }
  { print }
' "$SCRIPT_DIR/features/cloud-run.yaml" >"$TMP_DIR/features/cloud-run.yaml"

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$PROJECT" \
  --from-template="$TMP_DIR/template.yaml" \
  --format="value(revision)")

gcloud beta apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --service-account="$SA_EMAIL" \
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

CLOUD_RUN_URL="$CLOUD_RUN_URL" "$SCRIPT_DIR/test/smoke.sh"

PROXY_URL="https://${APIGEE_HOST%/}/v1/samples/cloud-run-sample"
echo " "
echo "All the Apigee and Cloud Run artifacts are successfully deployed!"
echo " "
echo "Your Proxy URL is: $PROXY_URL"
echo "-----------------------------"
echo " "
echo "To test the API Proxy:"
echo " "
echo "curl -i \"$PROXY_URL\""
