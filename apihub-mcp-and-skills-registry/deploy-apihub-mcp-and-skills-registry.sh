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

for var in PROJECT APIHUB_REGION; do
  val="${!var:-}"
  if [ -z "$val" ] || [[ "$val" == \<*\> ]]; then
    echo "Variable $var is not set (edit env.sh and replace placeholders first)." >&2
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
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HUB_BASE="https://apihub.googleapis.com/v1/projects/$PROJECT/locations/$APIHUB_REGION"
ATTR_ID="sample-agent-capability-type"
MCP_API_ID="sample-weather-mcp-server"
SKILL_API_ID="sample-apigee-review-skill"

gcloud config set project "$PROJECT"

echo "1. Verifying API hub instance exists in $PROJECT/$APIHUB_REGION..."
gcloud apihub api-hub-instances lookup \
  --project="$PROJECT" \
  --location="$APIHUB_REGION" \
  --format="value(apiHubInstance.state)" >/dev/null

echo "2. Ensuring custom attribute '$ATTR_ID' exists..."
if gcloud apihub attributes describe "$ATTR_ID" \
  --project="$PROJECT" \
  --location="$APIHUB_REGION" >/dev/null 2>&1; then
  echo "   Attribute $ATTR_ID already exists."
else
  gcloud apihub attributes create "$ATTR_ID" \
    --project="$PROJECT" \
    --location="$APIHUB_REGION" \
    --display-name="Sample Agent Capability Type" \
    --description="Classifies registered agentic assets in API hub (MCP servers, agent skills, and A2A agents)." \
    --scope=api \
    --data-type=enum \
    --cardinality=1 \
    --allowed-values="id=mcp-tool-server,displayName=MCP Tool Server,description=Model Context Protocol tool endpoint" \
    --allowed-values="id=agent-skill,displayName=Agent Skill,description=Reusable agentskills.io skill package" \
    --allowed-values="id=a2a-agent,displayName=A2A Agent,description=Agent2Agent protocol service" >/dev/null
  echo "   Created attribute $ATTR_ID."
fi

upsert_hub_api() {
  local api_id="$1"
  local payload="$2"
  local status
  status=$(curl -sS -o /dev/null -w "%{http_code}" \
    -H "Authorization: Bearer $TOKEN" \
    "$HUB_BASE/apis/$api_id")
  if [ "$status" = "200" ]; then
    echo "   API $api_id already exists; updating metadata..."
    curl -fsS -X PATCH \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "$payload" \
      "$HUB_BASE/apis/$api_id?updateMask=displayName,description,apiStyle,attributes,documentation" >/dev/null
  else
    echo "   Registering API $api_id..."
    curl -fsS -X POST \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "$payload" \
      "$HUB_BASE/apis?apiId=$api_id" >/dev/null
  fi
}

echo "3. Registering MCP API '$MCP_API_ID' with apiStyle=mcp-api..."
MCP_API_PAYLOAD=$(cat <<EOF
{
  "displayName": "Sample Weather MCP Server",
  "description": "Governed Model Context Protocol tool server exposing weather lookup and forecast tools.",
  "owner": {
    "displayName": "Platform API Team",
    "email": "platform-apis@example.com"
  },
  "apiStyle": {
    "enumValues": {
      "values": [{ "id": "mcp-api" }]
    }
  },
  "attributes": {
    "projects/$PROJECT/locations/$APIHUB_REGION/attributes/$ATTR_ID": {
      "enumValues": {
        "values": [{ "id": "mcp-tool-server" }]
      }
    }
  }
}
EOF
)
upsert_hub_api "$MCP_API_ID" "$MCP_API_PAYLOAD"

echo "4. Ensuring version 'v1-0-0' and OpenAPI spec exist for '$MCP_API_ID'..."
if ! gcloud apihub apis versions describe "v1-0-0" \
  --api="$MCP_API_ID" \
  --project="$PROJECT" \
  --location="$APIHUB_REGION" >/dev/null 2>&1; then
  gcloud apihub apis versions create "v1-0-0" \
    --api="$MCP_API_ID" \
    --project="$PROJECT" \
    --location="$APIHUB_REGION" \
    --display-name="v1.0.0" \
    --description="Initial MCP tool catalog version" >/dev/null
fi

SPEC_B64=$(base64 < "$SCRIPT_DIR/specs/weather-tools-openapi.yaml" | tr -d '\n')
SPEC_PAYLOAD=$(jq -n --arg b64 "$SPEC_B64" '{
  displayName: "Weather Tools OpenAPI",
  specType: { enumValues: { values: [{ id: "openapi" }] } },
  parsingMode: "STRICT",
  contents: {
    contents: $b64,
    mimeType: "application/yaml"
  }
}')
SPEC_STATUS=$(curl -sS -o /dev/null -w "%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/specs/weather-openapi")
if [ "$SPEC_STATUS" = "200" ]; then
  curl -fsS -X PATCH \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$SPEC_PAYLOAD" \
    "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/specs/weather-openapi?updateMask=displayName,specType,contents" >/dev/null
else
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$SPEC_PAYLOAD" \
    "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/specs?specId=weather-openapi" >/dev/null
fi

echo "5. Registering native MCP tool operations on '$MCP_API_ID/v1-0-0'..."
upsert_mcp_tool() {
  local op_id="$1"
  local payload="$2"
  local status
  status=$(curl -sS -o /dev/null -w "%{http_code}" \
    -H "Authorization: Bearer $TOKEN" \
    "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/operations/$op_id")
  if [ "$status" = "200" ]; then
    curl -fsS -X PATCH \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "$payload" \
      "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/operations/$op_id?updateMask=details" >/dev/null
  else
    curl -fsS -X POST \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "$payload" \
      "$HUB_BASE/apis/$MCP_API_ID/versions/v1-0-0/operations?api_operation_id=$op_id" >/dev/null
  fi
}

WEATHER_TOOL_PAYLOAD=$(cat <<'EOF'
{
  "details": {
    "description": "Fetches current weather conditions for a given city.",
    "deprecated": false,
    "mcpTool": {
      "name": "get_current_weather",
      "title": "Get Current Weather",
      "description": "Fetches current weather conditions for a given city.",
      "annotations": {
        "title": "Current Weather Lookup",
        "readOnlyHint": true,
        "destructiveHint": false,
        "idempotentHint": true,
        "openWorldHint": true
      },
      "inputSchema": {
        "jsonSchema": {
          "type": "object",
          "properties": {
            "city": { "type": "string", "description": "City name" }
          },
          "required": ["city"]
        }
      },
      "outputSchema": {
        "jsonSchema": {
          "type": "object",
          "properties": {
            "city": { "type": "string" },
            "temperatureC": { "type": "number" },
            "conditions": { "type": "string" }
          }
        }
      }
    }
  }
}
EOF
)

FORECAST_TOOL_PAYLOAD=$(cat <<'EOF'
{
  "details": {
    "description": "Fetches a 3-day weather forecast for a given city.",
    "deprecated": false,
    "mcpTool": {
      "name": "get_weather_forecast",
      "title": "Get Weather Forecast",
      "description": "Fetches a 3-day weather forecast for a given city.",
      "annotations": {
        "title": "3-Day Weather Forecast",
        "readOnlyHint": true,
        "destructiveHint": false,
        "idempotentHint": true,
        "openWorldHint": true
      },
      "inputSchema": {
        "jsonSchema": {
          "type": "object",
          "properties": {
            "city": { "type": "string", "description": "City name" }
          },
          "required": ["city"]
        }
      },
      "outputSchema": {
        "jsonSchema": {
          "type": "object",
          "properties": {
            "city": { "type": "string" },
            "days": { "type": "array", "items": { "type": "string" } }
          }
        }
      }
    }
  }
}
EOF
)

upsert_mcp_tool "get-current-weather" "$WEATHER_TOOL_PAYLOAD"
upsert_mcp_tool "get-weather-forecast" "$FORECAST_TOOL_PAYLOAD"

echo "6. Registering Agent Skill entry '$SKILL_API_ID' in API hub..."
SKILL_API_PAYLOAD=$(cat <<EOF
{
  "displayName": "Sample Apigee Proxy Review Skill",
  "description": "agentskills.io skill manifest cataloged in API hub for enterprise agent discovery and governance.",
  "owner": {
    "displayName": "Platform API Team",
    "email": "platform-apis@example.com"
  },
  "documentation": {
    "externalUri": "https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apigee-agent-skills/skills/apigee-proxy-review"
  },
  "attributes": {
    "projects/$PROJECT/locations/$APIHUB_REGION/attributes/$ATTR_ID": {
      "enumValues": {
        "values": [{ "id": "agent-skill" }]
      }
    }
  }
}
EOF
)
upsert_hub_api "$SKILL_API_ID" "$SKILL_API_PAYLOAD"

if ! gcloud apihub apis versions describe "v1-0-0" \
  --api="$SKILL_API_ID" \
  --project="$PROJECT" \
  --location="$APIHUB_REGION" >/dev/null 2>&1; then
  gcloud apihub apis versions create "v1-0-0" \
    --api="$SKILL_API_ID" \
    --project="$PROJECT" \
    --location="$APIHUB_REGION" \
    --display-name="1.0.0" \
    --description="Initial governed skill release" >/dev/null
fi

echo ""
echo "Registration complete."
echo "API hub Console: https://console.cloud.google.com/apigee/api-hub/apis?project=$PROJECT"
echo ""
echo "Running verification tests..."
TOKEN="$TOKEN" "$SCRIPT_DIR/test/smoke.sh"
