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

if [ -z "${PROJECT:-}" ]; then
  echo "No PROJECT variable set" >&2
  exit 1
fi

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

PROXY_NAME="data-deidentification"
SA_NAME_PREFIX="samples-data-deid-"
DLP_BASE="https://dlp.googleapis.com"

gcloud config set project "$PROJECT"

# Prefer ADC token for direct REST calls to dlp.googleapis.com (compatible with CBA-enforced orgs),
# falling back to the active gcloud user token when ADC is not configured.
TOKEN="${APIGEE_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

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

echo "Checking project IAM bindings for ${SA_NAME_PREFIX}* service accounts..."
POLICY_JSON=$(gcloud projects get-iam-policy "$PROJECT" --format=json)
for role in roles/dlp.deidentifyTemplatesReader roles/dlp.user; do
  while IFS= read -r member; do
    if [ -n "$member" ]; then
      echo "Removing IAM binding $role for $member..."
      gcloud projects remove-iam-policy-binding "$PROJECT" \
        --member="$member" \
        --role="$role" \
        --condition=None >/dev/null
    fi
  done < <(printf '%s' "$POLICY_JSON" | jq -r --arg r "$role" --arg p "$SA_NAME_PREFIX" '
    (.bindings // [])[] | select(.role == $r) | (.members // [])[] |
    select(startswith("serviceAccount:") and contains($p))
  ')
done

echo "Checking service accounts with prefix $SA_NAME_PREFIX..."
while IFS= read -r sa; do
  if [ -n "$sa" ]; then
    echo "Deleting service account $sa..."
    gcloud iam service-accounts delete "$sa" --project="$PROJECT" --quiet
  fi
done < <(gcloud iam service-accounts list \
  --project="$PROJECT" \
  --filter="email~^${SA_NAME_PREFIX}" \
  --format="value(email)")

echo "Checking sample Cloud DLP de-identification templates..."
NEXT_PAGE_TOKEN="start"
QUERY=""
while [ -n "$NEXT_PAGE_TOKEN" ]; do
  RESP=$(curl -fsS \
    -H "Authorization: Bearer $TOKEN" \
    -H "x-goog-user-project: $PROJECT" \
    "${DLP_BASE}/v2/projects/${PROJECT}/deidentifyTemplates${QUERY}")
  while IFS= read -r tmpl_name; do
    if [ -n "$tmpl_name" ]; then
      echo "Deleting DLP de-identification template $tmpl_name..."
      curl -fsS -X DELETE \
        -H "Authorization: Bearer $TOKEN" \
        -H "x-goog-user-project: $PROJECT" \
        "${DLP_BASE}/v2/${tmpl_name}" >/dev/null
    fi
  done < <(printf '%s' "$RESP" | jq -r '(.deidentifyTemplates // [])[] | select((.description // "") | startswith("apigee-deid-sample")) | .name')
  NEXT_PAGE_TOKEN=$(printf '%s' "$RESP" | jq -r '.nextPageToken // empty')
  if [ -n "$NEXT_PAGE_TOKEN" ]; then
    QUERY="?pageToken=${NEXT_PAGE_TOKEN}"
  else
    QUERY=""
  fi
done

echo "Cleanup complete!"
