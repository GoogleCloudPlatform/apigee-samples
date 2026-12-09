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

for cmd in gcloud curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPTPATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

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

echo "Deploying Traffic Mirroring Shared Flow"
REV=$(apigeecli sharedflows create bundle -f "$SCRIPTPATH/sharedflowbundle" -n traffic-mirroring --org "$PROJECT" --token "$TOKEN" --disable-check | jq -r 'try (.revision // empty) catch empty')
if [ -z "$REV" ]; then
  echo "Error: Failed to obtain revision for traffic-mirroring shared flow." >&2
  exit 1
fi
apigeecli sharedflows deploy --wait --name traffic-mirroring --ovr --rev "$REV" --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check

echo " "
echo "Deploying Example Proxy"
REV=$(apigeecli apis create bundle -f "$SCRIPTPATH/example-proxy/apiproxy" -n traffic-mirror-example --org "$PROJECT" --token "$TOKEN" --disable-check | jq -r 'try (.revision // empty) catch empty')
if [ -z "$REV" ]; then
  echo "Error: Failed to obtain revision for traffic-mirror-example proxy." >&2
  exit 1
fi
apigeecli apis deploy --wait --name traffic-mirror-example --ovr --rev "$REV" --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check

"$SCRIPTPATH/test/smoke.sh"

echo " "
echo "============================="
echo "Traffic Mirroring Shared Flow is deployed!"
echo "============================="
echo " "
echo "Example API Endpoint:"
echo "  https://$APIGEE_HOST/v1/samples/traffic-mirror/get"
echo " "
echo "Try it:"
echo "  curl https://$APIGEE_HOST/v1/samples/traffic-mirror/get"
echo " "
