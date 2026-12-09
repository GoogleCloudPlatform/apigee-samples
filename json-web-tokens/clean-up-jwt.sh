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

for var in PROJECT APIGEE_ENV; do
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

PROXY_NAME="json-web-tokens"
KVM_NAME="jwt-keys"

gcloud config set project "$PROJECT"

if ! command -v apigeecli >/dev/null 2>&1; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if ! command -v apigeecli >/dev/null 2>&1; then
    echo "Installing apigeecli..."
    curl -fsS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  fi
fi

# Prefer ADC token for third-party REST clients (compatible with CBA-enforced orgs),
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

EXISTING_KVMS=$(apigeecli kvms list --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "[]")
if printf '%s' "$EXISTING_KVMS" | jq -e --arg k "$KVM_NAME" 'type == "array" and any(.[]; . == $k)' >/dev/null 2>&1; then
  echo "Deleting environment KVM $KVM_NAME..."
  apigeecli kvms delete --org "$PROJECT" --env "$APIGEE_ENV" --name "$KVM_NAME" --token "$TOKEN" --disable-check >/dev/null
else
  echo "KVM $KVM_NAME does not exist."
fi

echo "Cleanup complete!"
