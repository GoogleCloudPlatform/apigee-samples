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

for var in APIGEE_PROJECT PROJECT_P1 REGION_P1 APIGEE_ENV APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="llm-logging-v1"
SA_SHORT="ai-logger"
SA_EMAIL="${SA_SHORT}@${APIGEE_PROJECT}.iam.gserviceaccount.com"

gcloud config set project "$APIGEE_PROJECT"

echo "Ensuring Service Account $SA_EMAIL exists..."
if gcloud iam service-accounts describe "$SA_EMAIL" --project="$APIGEE_PROJECT" --quiet >/dev/null 2>&1; then
  echo "Service Account $SA_EMAIL already exists."
else
  gcloud iam service-accounts create "$SA_SHORT" \
    --description="Logging client" \
    --display-name="$SA_SHORT" \
    --project="$APIGEE_PROJECT"
  echo "Waiting for Service Account propagation..."
  sleep 10
fi

for role in "roles/logging.logWriter" "roles/iam.serviceAccountUser"; do
  gcloud projects add-iam-policy-binding "$APIGEE_PROJECT" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="$role" \
    --condition=None \
    --quiet >/dev/null
done

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
cp -R "$SCRIPT_DIR/features" "$TMP_DIR/features"

awk \
  -v project_p1="$PROJECT_P1" \
  -v region_p1="$REGION_P1" '
BEGIN {
  vals["ProjectP1"] = project_p1
  vals["RegionP1"] = region_p1
  cur = ""
}
{
  sub(/\r$/, "")
  if ($0 ~ /^[[:space:]]*-[[:space:]]*name:[[:space:]]*/) {
    line = $0
    sub(/^[[:space:]]*-[[:space:]]*name:[[:space:]]*/, "", line)
    sub(/[[:space:]]*$/, "", line)
    cur = line
    print $0
    next
  }
  if (cur in vals && $0 ~ /^[[:space:]]*default:[[:space:]]*/) {
    match($0, /^[[:space:]]*/)
    indent = substr($0, 1, RLENGTH)
    print indent "default: \"" vals[cur] "\""
    cur = ""
    next
  }
  print $0
}' "$SCRIPT_DIR/template.yaml" >"$TMP_DIR/template.yaml"

echo "Importing Apigee proxy $PROXY_NAME from feature template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --from-template="$TMP_DIR/template.yaml" \
  --organization="$APIGEE_PROJECT" \
  --format="value(revision)")

if [ -z "$REV" ]; then
  echo "Failed to import proxy $PROXY_NAME from template." >&2
  exit 1
fi

echo "Deploying $PROXY_NAME revision $REV to environment $APIGEE_ENV with service account $SA_EMAIL..."
gcloud beta apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$APIGEE_PROJECT" \
  --service-account="$SA_EMAIL" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to become READY..."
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
  echo "Timed out waiting for $PROXY_NAME revision $REV deployment to become READY (last state: ${STATE:-unknown})." >&2
  exit 1
fi

echo ""
echo "All Apigee artifacts are successfully deployed!"
echo "You can now run ./test/smoke.sh or go back to the Colab notebook to test the sample."
echo ""
echo "Your PROJECT_ID is: $PROJECT_P1"
echo "Your LOCATION is: $REGION_P1"
echo "Your API_ENDPOINT is: https://${APIGEE_HOST%/}/v1/samples/llm-logging"
