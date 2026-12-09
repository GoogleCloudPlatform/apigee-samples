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

for cmd in gcloud curl jq awk od; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SA_BASE="example-cloudlogger-sa-"
PROXY_NAME="sample-cloud-logging"
SA_FILE="$SCRIPT_DIR/.sa_name"

gcloud config set project "$PROJECT"

if [ -z "$(gcloud services list --enabled --project="$PROJECT" --filter="config.name=logging.googleapis.com" --format="value(config.name)")" ]; then
  echo "Enabling logging.googleapis.com..."
  gcloud services enable logging.googleapis.com --project="$PROJECT"
else
  echo "logging.googleapis.com is already enabled."
fi

SA_NAME=""
if [ -f "$SA_FILE" ]; then
  CANDIDATE=$(tr -d '[:space:]' <"$SA_FILE")
  if [ -n "$CANDIDATE" ] && gcloud iam service-accounts describe "${CANDIDATE}@${PROJECT}.iam.gserviceaccount.com" --project="$PROJECT" >/dev/null 2>&1; then
    SA_NAME="$CANDIDATE"
    echo "Reusing existing service account ${SA_NAME}@${PROJECT}.iam.gserviceaccount.com..."
  fi
fi

if [ -z "$SA_NAME" ]; then
  # Use a unique suffix to avoid cached tokens from deleted/recreated SAs with the same email.
  RAND_HEX=$(od -An -tx1 -N3 /dev/urandom | tr -d ' \n')
  SA_NAME="${SA_BASE}${RAND_HEX}"
  SA_EMAIL="${SA_NAME}@${PROJECT}.iam.gserviceaccount.com"
  echo "Creating service account $SA_EMAIL..."
  gcloud iam service-accounts create "$SA_NAME" \
    --display-name="Apigee Sample Cloud Logging SA" \
    --project="$PROJECT"
  printf "%s\n" "$SA_NAME" >"$SA_FILE"
else
  SA_EMAIL="${SA_NAME}@${PROJECT}.iam.gserviceaccount.com"
fi

echo "Granting roles/logging.logWriter to $SA_EMAIL..."
IAM_BOUND=false
attempts=0
while ((attempts < 12)); do
  if gcloud projects add-iam-policy-binding "$PROJECT" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="roles/logging.logWriter" \
    --condition=None \
    --quiet >/dev/null 2>&1; then
    IAM_BOUND=true
    break
  fi
  echo "Waiting for service account propagation before retrying IAM binding..."
  sleep 5
  attempts=$((attempts + 1))
done
if [ "$IAM_BOUND" != "true" ]; then
  echo "Failed to bind roles/logging.logWriter for $SA_EMAIL on $PROJECT." >&2
  exit 1
fi

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$PROJECT" \
  --from-template="$SCRIPT_DIR/template.yaml" \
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

"$SCRIPT_DIR/test/smoke.sh"

PROXY_URL="https://${APIGEE_HOST%/}/v1/samples/cloud-logging"
echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Generate calls with:"
echo "  curl -i \"$PROXY_URL\""
echo " "
echo "Read the logs from Cloud Logging with:"
echo "  gcloud logging read \"logName=projects/${PROJECT}/logs/apigee\" --project=\"$PROJECT\" --limit=5"
