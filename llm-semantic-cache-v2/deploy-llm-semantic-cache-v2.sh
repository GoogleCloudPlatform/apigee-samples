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

for var in PROJECT REGION EMBEDDINGS_MODEL_ID NEAREST_NEIGHBOR_DISTANCE CACHE_ENTRY_TTL_SEC APIGEE_ENV APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud curl jq awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="llm-semantic-cache-v2"
SA_SHORT="ai-client"
SA_EMAIL="${SA_SHORT}@${PROJECT}.iam.gserviceaccount.com"
INDEX_ID_NAME="semantic_cache_index_endpoint_deployment"

gcloud config set project "$PROJECT"

echo "Ensuring Service Account $SA_EMAIL exists..."
if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT" --quiet >/dev/null 2>&1; then
  echo "Service Account $SA_EMAIL already exists."
else
  gcloud iam service-accounts create "$SA_SHORT" \
    --description="semantic cache client" \
    --display-name="ai-client" \
    --project="$PROJECT"
  echo "Waiting for Service Account propagation..."
  sleep 10
fi

for role in "roles/aiplatform.user" "roles/iam.serviceAccountUser"; do
  gcloud projects add-iam-policy-binding "$PROJECT" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="$role" \
    --condition=None \
    --quiet >/dev/null
done

PROJECT_NUMBER="$(gcloud projects describe "$PROJECT" --format="value(projectNumber)")"

INDEXES_JSON=$(gcloud ai indexes list --project="$PROJECT" --region="$REGION" --format="json")
INDEX_ID=$(echo "$INDEXES_JSON" | jq -r 'first(.[] | select(.displayName=="semantic-cache-index") | .name | select(type == "string") | split("/") | .[5]) // empty')

ENDPOINTS_JSON=$(gcloud ai index-endpoints list --project="$PROJECT" --region="$REGION" --format="json")
INDEX_ENDPOINT_ID=$(echo "$ENDPOINTS_JSON" | jq -r 'first(.[] | select(.displayName=="semantic-cache-index-endpoint") | .name | select(type == "string") | split("/") | .[5]) // empty')
PUBLIC_ENDPOINT_SUBDOMAIN=$(echo "$ENDPOINTS_JSON" | jq -r 'first(.[] | select(.displayName=="semantic-cache-index-endpoint") | .publicEndpointDomainName | select(type == "string") | split(".") | .[0]) // empty')

if [ -z "$INDEX_ID" ] || [ -z "$INDEX_ENDPOINT_ID" ] || [ -z "$PUBLIC_ENDPOINT_SUBDOMAIN" ]; then
  echo "Missing Vertex AI Vector Search resources in region $REGION." >&2
  echo "Create and deploy semantic-cache-index and semantic-cache-index-endpoint first (see docs/cloudshell-tutorial.md)." >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
cp -R "$SCRIPT_DIR/features" "$TMP_DIR/features"
cp -R "$SCRIPT_DIR/cleanup-semantic-cache-v1" "$TMP_DIR/cleanup-semantic-cache-v1"

awk \
  -v project_id="$PROJECT" \
  -v project_number="$PROJECT_NUMBER" \
  -v region="$REGION" \
  -v embeddings_model="$EMBEDDINGS_MODEL_ID" \
  -v subdomain="$PUBLIC_ENDPOINT_SUBDOMAIN" \
  -v index_endpoint_id="$INDEX_ENDPOINT_ID" \
  -v index_id="$INDEX_ID" \
  -v deployed_index_id="$INDEX_ID_NAME" \
  -v distance="$NEAREST_NEIGHBOR_DISTANCE" \
  -v ttl="$CACHE_ENTRY_TTL_SEC" '
BEGIN {
  vals["ProjectId"] = project_id
  vals["ProjectNumber"] = project_number
  vals["Region"] = region
  vals["EmbeddingsModelId"] = embeddings_model
  vals["PublicEndpointSubdomain"] = subdomain
  vals["IndexEndpointId"] = index_endpoint_id
  vals["IndexId"] = index_id
  vals["DeployedIndexId"] = deployed_index_id
  vals["NearestNeighborDistance"] = distance
  vals["CacheEntryTtlSec"] = ttl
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
  --organization="$PROJECT" \
  --format="value(revision)")

if [ -z "$REV" ]; then
  echo "Failed to import proxy $PROXY_NAME from template." >&2
  exit 1
fi

echo "Deploying $PROXY_NAME revision $REV to environment $APIGEE_ENV with service account $SA_EMAIL..."
gcloud beta apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --service-account="$SA_EMAIL" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to become READY..."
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
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV deployment to become READY (last state: ${STATE:-unknown})." >&2
  exit 1
fi

FIND_NEIGHBORS_URL="https://${PUBLIC_ENDPOINT_SUBDOMAIN}.${REGION}-${PROJECT_NUMBER}.vdb.vertexai.goog/v1/projects/${PROJECT_NUMBER}/locations/${REGION}/indexEndpoints/${INDEX_ENDPOINT_ID}:findNeighbors"
REMOVE_DATAPOINTS_URL="https://${REGION}-aiplatform.googleapis.com/v1/projects/${PROJECT_NUMBER}/locations/${REGION}/indexes/${INDEX_ID}:removeDatapoints"

jq \
  --arg find_url "$FIND_NEIGHBORS_URL" \
  --arg remove_url "$REMOVE_DATAPOINTS_URL" \
  '.param_overrides |= map(
    if .key == "embeddings_db_find_neighbors_url" then .defaultValue.stringValue = $find_url
    elif .key == "embeddings_db_remove_datapoints_url" then .defaultValue.stringValue = $remove_url
    else . end
  )' "$TMP_DIR/cleanup-semantic-cache-v1/dev/overrides/overrides.json" \
  >"$TMP_DIR/overrides.json"
mv "$TMP_DIR/overrides.json" "$TMP_DIR/cleanup-semantic-cache-v1/dev/overrides/overrides.json"

jq --arg sa "$SA_EMAIL" '.decryptedCredential.serviceAccountCredentials.serviceAccount = $sa' \
  "$TMP_DIR/cleanup-semantic-cache-v1/dev/authconfigs/ai-client.json" \
  >"$TMP_DIR/ai-client.json"
mv "$TMP_DIR/ai-client.json" "$TMP_DIR/cleanup-semantic-cache-v1/dev/authconfigs/ai-client.json"

echo "Provisioning Application Integration (if not already provisioned)..."
PROVISION_CODE=$(curl -sS -o "$TMP_DIR/provision.out" -w "%{http_code}" --request POST \
  "https://integrations.googleapis.com/v1/projects/$PROJECT/locations/$REGION/clients:provision" \
  --header "Authorization: Bearer $TOKEN" \
  --header 'Accept: application/json' \
  --header 'Content-Type: application/json' \
  --data '{"provisionGmek":false,"createSampleWorkflows":false}' \
  --compressed)

if [ "$PROVISION_CODE" != "200" ] && [ "$PROVISION_CODE" != "409" ]; then
  echo "Application Integration provisioning returned HTTP $PROVISION_CODE:" >&2
  cat "$TMP_DIR/provision.out" >&2
  exit 1
fi

export PATH="$PATH:$HOME/.integrationcli/bin"
if ! command -v integrationcli >/dev/null 2>&1; then
  echo "Installing integrationcli..."
  curl -fsSL https://raw.githubusercontent.com/GoogleCloudPlatform/application-integration-management-toolkit/main/downloadLatest.sh | sh -
fi

integrationcli prefs set --reg="$REGION" --proj="$PROJECT" -t "$TOKEN"

echo "Deploying Semantic Cache Cleanup utility..."
integrationcli integrations apply -e dev -f "$TMP_DIR/cleanup-semantic-cache-v1/"

echo ""
echo "You can review the deployed semantic cache cleanup utility here: https://console.cloud.google.com/integrations/edit/cleanup-semantic-cache-v1/locations/$REGION?project=$PROJECT"
echo ""
echo "You can now go back to the Colab notebook to test the sample or run ./test/smoke.sh."
echo "Your PROJECT_ID is: $PROJECT"
echo "Your REGION is: $REGION"
echo "Your API_ENDPOINT is: https://$APIGEE_HOST/v2/samples/llm-semantic-cache"
