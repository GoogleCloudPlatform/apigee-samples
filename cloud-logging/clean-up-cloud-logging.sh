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

for cmd in gcloud jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SA_BASE="example-cloudlogger-sa-"
PROXY_NAME="sample-cloud-logging"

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

echo "Checking roles/logging.logWriter IAM bindings for ${SA_BASE}*..."
MEMBERS=$(gcloud projects get-iam-policy "$PROJECT" --format=json |
  jq -r --arg prefix "$SA_BASE" '
    (.bindings // [])[]
    | select(.role == "roles/logging.logWriter" and (.condition == null))
    | (.members // [])[]
    | select(startswith("serviceAccount:") and contains($prefix))
  ')

if [ -n "$MEMBERS" ]; then
  while IFS= read -r member; do
    if [ -n "$member" ]; then
      echo "Removing roles/logging.logWriter binding for $member..."
      gcloud projects remove-iam-policy-binding "$PROJECT" \
        --member="$member" \
        --role="roles/logging.logWriter" \
        --condition=None \
        --quiet >/dev/null
    fi
  done <<<"$MEMBERS"
else
  echo "No matching IAM bindings found."
fi

echo "Checking service accounts matching ${SA_BASE}*..."
SAS=$(gcloud iam service-accounts list \
  --project="$PROJECT" \
  --filter="email:${SA_BASE}*" \
  --format="value(email)" 2>/dev/null || true)

if [ -n "$SAS" ]; then
  while IFS= read -r sa; do
    if [ -n "$sa" ]; then
      echo "Deleting service account $sa..."
      gcloud iam service-accounts delete "$sa" --project="$PROJECT" --quiet
    fi
  done <<<"$SAS"
else
  echo "No matching service accounts found."
fi

rm -f "$SCRIPT_DIR/.sa_name" "$SCRIPT_DIR/.apiproxy.shasum"

echo "Cleanup complete!"
