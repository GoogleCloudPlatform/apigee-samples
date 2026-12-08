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

for var in PROJECT_ID REGION APIGEE_ENV APIGEE_HOST SERVICE_ACCOUNT_NAME; do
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
PROXY_NAME="llm-sse-logging"
SA_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"

echo "Enabling required GCP APIs..."
gcloud services enable logging.googleapis.com aiplatform.googleapis.com --project="$PROJECT_ID"

echo "Ensuring Service Account $SA_EMAIL exists..."
if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT_ID" --quiet >/dev/null 2>&1; then
  echo "Service Account $SA_EMAIL already exists."
else
  gcloud iam service-accounts create "$SERVICE_ACCOUNT_NAME" \
    --display-name="LLM SSE Logging Proxy Service Account" \
    --project="$PROJECT_ID"
  echo "Waiting for Service Account propagation..."
  sleep 10
fi

echo "Ensuring IAM roles are granted to $SA_EMAIL..."
for role in \
  "roles/apigee.analyticsEditor" \
  "roles/logging.logWriter" \
  "roles/aiplatform.user" \
  "roles/iam.serviceAccountUser"; do
  gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="$role" \
    --condition=None \
    --quiet >/dev/null
done

echo "Importing Apigee proxy $PROXY_NAME from feature template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --from-template="$SCRIPT_DIR/template.yaml" \
  --organization="$PROJECT_ID" \
  --format="value(revision)")

if [ -z "$REV" ]; then
  echo "Failed to import proxy $PROXY_NAME from template." >&2
  exit 1
fi

echo "Deploying $PROXY_NAME revision $REV to environment $APIGEE_ENV with service account $SA_EMAIL..."
gcloud beta apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT_ID" \
  --service-account="$SA_EMAIL" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to become READY..."
READY=false
attempts=0
while ((attempts < 60)); do
  STATE=$(gcloud apigee deployments describe "$REV" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT_ID" \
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

export PROXY_URL="$APIGEE_HOST/v1/samples/llm-sse-logging"

echo ""
echo "All the Apigee artifacts are successfully deployed!"
echo ""
echo "Your Proxy URL is: https://$PROXY_URL"
echo ""
echo "Run the smoke tests:"
echo "  ./test/smoke.sh"
echo ""
echo "Or run a manual SSE request:"
echo "curl --location \"https://$PROXY_URL/v1/projects/$PROJECT_ID/locations/$REGION/publishers/google/models/gemini-2.5-flash:streamGenerateContent?alt=sse\" \\"
echo "  --header \"Content-Type: application/json\" \\"
echo "  --data '{\"contents\":[{\"role\":\"user\",\"parts\":[{\"text\":\"Suggest a name for a flower shop\"}]}],\"generationConfig\":{\"candidateCount\":1}}'"
echo ""
echo "You can now go back to the Colab notebook to test the sample. You will need the following variables during your test."
echo "Your PROJECT_ID is: $PROJECT_ID"
echo "Your LOCATION is: $REGION"
echo "Your API_ENDPOINT is: https://$PROXY_URL"
