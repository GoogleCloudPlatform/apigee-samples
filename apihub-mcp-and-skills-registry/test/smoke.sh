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

if [ -z "${PROJECT:-}" ] || [ -z "${APIHUB_REGION:-}" ]; then
  echo "PROJECT and APIHUB_REGION must be set." >&2
  exit 1
fi

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

HUB_BASE="https://apihub.googleapis.com/v1/projects/$PROJECT/locations/$APIHUB_REGION"
ATTR_ID="sample-agent-capability-type"
MCP_API_ID="sample-weather-mcp-server"
SKILL_API_ID="sample-apigee-review-skill"

echo "1. Verify custom agentic taxonomy attribute '$ATTR_ID'..."
gcloud apihub attributes describe "$ATTR_ID" \
  --project="$PROJECT" \
  --location="$APIHUB_REGION" \
  --format=json | jq -e '.allowedValues | map(.id) | contains(["mcp-tool-server","agent-skill","a2a-agent"])' >/dev/null
echo "   PASS (attribute enum values verified)"

echo "2. Verify MCP API '$MCP_API_ID' has apiStyle=mcp-api, spec contents, and 2 native mcpTool operations..."
curl -fsS -H "Authorization: Bearer $TOKEN" "$HUB_BASE/apis/$MCP_API_ID" \
  | jq -e '.apiStyle.enumValues.values[0].id == "mcp-api"' >/dev/null
curl -fsS -H "Authorization: Bearer $TOKEN" "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/specs/weather-openapi:contents" \
  | jq -e '.mimeType == "application/yaml" and (.contents | length > 100)' >/dev/null
OPS_JSON=$(curl -fsS -H "Authorization: Bearer $TOKEN" "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/operations")
echo "$OPS_JSON" | jq -e '
  ([.apiOperations // [] | map(select(.details.mcpTool != null)) | .[].details.mcpTool.name] | sort) == ["get_current_weather", "get_weather_forecast"]
  and ((.apiOperations // [] | map(select(.details.mcpTool != null))) | all(.details.mcpTool.annotations.readOnlyHint == true))
' >/dev/null
echo "   PASS (mcp-api style, OpenAPI spec contents, and 2 native mcpTool operations verified)"

echo "3. Verify Agent Skill entry '$SKILL_API_ID' is tagged with agent-skill..."
curl -fsS -H "Authorization: Bearer $TOKEN" "$HUB_BASE/apis/$SKILL_API_ID" \
  | jq -e --arg attr "projects/$PROJECT/locations/$APIHUB_REGION/attributes/$ATTR_ID" \
    '.attributes[$attr].enumValues.values[0].id == "agent-skill"' >/dev/null
echo "   PASS (agent-skill attribute verified)"

echo "4. Verify API hub search discovers registered agentic assets..."
FOUND=false
for _ in 1 2 3 4 5 6 7 8 9 10; do
  SEARCH_RESP=$(curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d '{"query":"Weather MCP","filter":"resource_type = Api"}' \
    "$HUB_BASE:searchResources")
  if echo "$SEARCH_RESP" | jq -e --arg id "$MCP_API_ID" '.searchResults[]? | select(.resource.api.name? | strings | endswith($id))' >/dev/null; then
    FOUND=true
    break
  fi
  sleep 2
done
if [ "$FOUND" != "true" ]; then
  echo "FAIL: Timed out waiting for API hub searchResources to index $MCP_API_ID." >&2
  exit 1
fi
echo "   PASS (searchResources discovery verified)"

echo "All apihub-mcp-and-skills-registry tests passed."
