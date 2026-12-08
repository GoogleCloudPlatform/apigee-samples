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

for var in PROJECT REGION; do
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

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

PROXY_NAME="llm-semantic-cache-v2"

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
  gcloud apigee apis delete "$PROXY_NAME" \
    --organization="$PROJECT" \
    --quiet
else
  echo "Proxy $PROXY_NAME does not exist."
fi

export PATH="$PATH:$HOME/.integrationcli/bin"
if ! command -v integrationcli >/dev/null 2>&1; then
  echo "Installing integrationcli..."
  curl -fsSL https://raw.githubusercontent.com/GoogleCloudPlatform/application-integration-management-toolkit/main/downloadLatest.sh | sh -
fi

echo "Deleting Semantic Cache Cleanup utility (if present)..."
integrationcli prefs set --reg="$REGION" --proj="$PROJECT" -t "$TOKEN"
integrationcli integrations delete -n cleanup-semantic-cache-v1 >/dev/null 2>&1 || echo "Integration cleanup-semantic-cache-v1 does not exist."

INDEX_ENDPOINT_ID=$(gcloud ai index-endpoints list --project="$PROJECT" --region="$REGION" --format="json" | jq -r 'first(.[] | select(.displayName=="semantic-cache-index-endpoint") | .name | select(type == "string") | split("/") | .[5]) // empty')
if [ -n "$INDEX_ENDPOINT_ID" ]; then
  echo "Undeploying index from endpoint $INDEX_ENDPOINT_ID..."
  gcloud ai index-endpoints undeploy-index "$INDEX_ENDPOINT_ID" \
    --deployed-index-id=semantic_cache_index_endpoint_deployment \
    --region="$REGION" \
    --project="$PROJECT" \
    --quiet >/dev/null 2>&1 || true

  echo "Deleting Index Endpoint $INDEX_ENDPOINT_ID..."
  gcloud ai index-endpoints delete "$INDEX_ENDPOINT_ID" \
    --region="$REGION" \
    --project="$PROJECT" \
    --quiet
else
  echo "Index endpoint semantic-cache-index-endpoint does not exist."
fi

INDEX_ID=$(gcloud ai indexes list --project="$PROJECT" --region="$REGION" --format="json" | jq -r 'first(.[] | select(.displayName=="semantic-cache-index") | .name | select(type == "string") | split("/") | .[5]) // empty')
if [ -n "$INDEX_ID" ]; then
  echo "Deleting Index $INDEX_ID..."
  gcloud ai indexes delete "$INDEX_ID" \
    --region="$REGION" \
    --project="$PROJECT" \
    --quiet
else
  echo "Index semantic-cache-index does not exist."
fi

echo "Clean up complete!"
