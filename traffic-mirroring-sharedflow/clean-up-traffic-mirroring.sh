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

if ! command -v apigeecli >/dev/null 2>&1; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if ! command -v apigeecli >/dev/null 2>&1; then
    echo "Installing apigeecli..."
    curl -fsSL https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  fi
fi

# Prefer ADC token for third-party REST clients (compatible with CBA-enforced orgs),
# falling back to the active gcloud user token when ADC is not configured.
TOKEN="${APIGEE_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

echo "Undeploying and deleting Example Proxy"
PROXY_DEPLOYS=$(apigeecli apis listdeploy --name traffic-mirror-example --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
while IFS= read -r rev; do
  if [ -n "$rev" ]; then
    apigeecli apis undeploy --name traffic-mirror-example --env "$APIGEE_ENV" --rev "$rev" --org "$PROJECT" --token "$TOKEN" --disable-check
  fi
done < <(printf '%s' "$PROXY_DEPLOYS" | jq -r 'try (if type == "object" and (.deployments | type == "array") then .deployments[] | select(type == "object") | (.revision // empty) else empty end) catch empty')
if apigeecli apis get --name traffic-mirror-example --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  apigeecli apis delete --name traffic-mirror-example --org "$PROJECT" --token "$TOKEN" --disable-check
else
  echo "Proxy traffic-mirror-example does not exist."
fi

echo "Undeploying and deleting Traffic Mirroring Shared Flow"
SF_DEPLOYS=$(apigeecli sharedflows listdeploy --name traffic-mirroring --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
while IFS= read -r rev; do
  if [ -n "$rev" ]; then
    apigeecli sharedflows undeploy --name traffic-mirroring --env "$APIGEE_ENV" --rev "$rev" --org "$PROJECT" --token "$TOKEN" --disable-check
  fi
done < <(printf '%s' "$SF_DEPLOYS" | jq -r 'try (if type == "object" and (.deployments | type == "array") then .deployments[] | select(type == "object") | (.revision // empty) else empty end) catch empty')
if apigeecli sharedflows get --name traffic-mirroring --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  apigeecli sharedflows delete --name traffic-mirroring --org "$PROJECT" --token "$TOKEN" --disable-check
else
  echo "Shared flow traffic-mirroring does not exist."
fi

echo "Clean up complete!"
