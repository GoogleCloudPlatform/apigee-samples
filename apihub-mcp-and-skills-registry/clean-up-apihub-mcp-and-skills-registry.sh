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

if [ -z "${APIHUB_REGION:-}" ]; then
  echo "No APIHUB_REGION variable set" >&2
  exit 1
fi

if ! command -v gcloud >/dev/null 2>&1; then
  echo "Required command not found: gcloud" >&2
  exit 1
fi

ATTR_ID="sample-agent-capability-type"
MCP_API_ID="sample-weather-mcp-server"
SKILL_API_ID="sample-apigee-review-skill"

gcloud config set project "$PROJECT"

for api_id in "$MCP_API_ID" "$SKILL_API_ID"; do
  echo "Deleting API hub API '$api_id' (with versions, specs, and operations)..."
  gcloud apihub apis delete "$api_id" \
    --project="$PROJECT" \
    --location="$APIHUB_REGION" \
    --force \
    --quiet >/dev/null 2>&1 || true
done

echo "Deleting custom API hub attribute '$ATTR_ID'..."
gcloud apihub attributes delete "$ATTR_ID" \
  --project="$PROJECT" \
  --location="$APIHUB_REGION" \
  --quiet >/dev/null 2>&1 || true

echo "Cleanup complete."
