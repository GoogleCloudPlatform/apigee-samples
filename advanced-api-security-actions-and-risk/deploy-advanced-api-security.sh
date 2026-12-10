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

export PATH="$PATH:$HOME/.apigeecli/bin"
if ! command -v apigeecli >/dev/null 2>&1; then
  echo "Installing apigeecli..."
  curl -sS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="advanced-api-security-demo"
PRODUCT_NAME="advanced-api-security-demo-product"
DEV_EMAIL="advanced-api-security-dev@example.com"
APP_NAME="advanced-api-security-demo-app"
PROFILE_ID="sample-ai-and-api-posture"
MONITORING_ID="sample-security-monitoring"
ACTION_ID="sample-ip-asn-flag-action"
FEEDBACK_DISPLAY="sample-pentest-exclusion"
API_BASE="https://apigee.googleapis.com/v1/organizations/$PROJECT"

gcloud config set project "$PROJECT"

echo "Importing Apigee proxy $PROXY_NAME from feature template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --from-template="$SCRIPT_DIR/template.yaml" \
  --organization="$PROJECT" \
  --format="value(revision)")

if [ -z "$REV" ]; then
  echo "Failed to import proxy $PROXY_NAME from template." >&2
  exit 1
fi

echo "Deploying $PROXY_NAME revision $REV to environment $APIGEE_ENV..."
gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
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
  elif [ "$STATE" = "ERROR" ] || [ "$STATE" = "FAILED" ]; then
    echo "Deployment of $PROXY_NAME revision $REV failed with state: $STATE" >&2
    exit 1
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV deployment to become READY (last state: ${STATE:-unknown})." >&2
  exit 1
fi

echo "Ensuring API Product $PRODUCT_NAME exists..."
if ! apigeecli products get --name "$PRODUCT_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  apigeecli products create \
    --name "$PRODUCT_NAME" \
    --display-name "Advanced API Security Demo Product" \
    --envs "$APIGEE_ENV" \
    --proxies "$PROXY_NAME" \
    --approval auto \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

echo "Ensuring Developer $DEV_EMAIL exists..."
if ! apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  apigeecli developers create \
    --user "advanced-api-security-dev" \
    --email "$DEV_EMAIL" \
    --first "Security" \
    --last "Developer" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

echo "Ensuring Developer App $APP_NAME exists..."
APP_JSON=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || true)
if [ "$(echo "$APP_JSON" | jq -r 'type' 2>/dev/null || echo 'invalid')" != "array" ]; then
  apigeecli apps create \
    --name "$APP_NAME" \
    --email "$DEV_EMAIL" \
    --prods "$PRODUCT_NAME" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
  APP_JSON=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check)
fi
API_KEY=$(echo "$APP_JSON" | jq -r 'if type == "array" then first(.[0].credentials[]?.consumerKey) // empty else empty end')
if [ -z "$API_KEY" ]; then
  echo "Failed to retrieve API key for $APP_NAME." >&2
  exit 1
fi

echo "Ensuring Risk Assessment v2 Security Profile $PROFILE_ID exists..."
PROFILE_PAYLOAD=$(cat <<'EOF'
{
  "description": "Custom v2 profile scoring classic API controls and AI prompt sanitization.",
  "risk_assessment_type": "APIGEE",
  "profile_assessment_configs": {
    "auth-policies-check": { "weight": "MAJOR" },
    "continue-on-error-auth-policies-check": { "weight": "MAJOR" },
    "threat-policies-check": { "weight": "MODERATE" },
    "traffic-management-policies-check": { "weight": "MODERATE" },
    "cors-policies-check": { "weight": "MINOR" },
    "sanitize-user-prompt-policy-check": { "weight": "MINOR" }
  }
}
EOF
)
STATUS=$(curl -sS -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TOKEN" "$API_BASE/securityProfilesV2/$PROFILE_ID")
if [ "$STATUS" = "200" ]; then
  curl -fsS -X PATCH \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$PROFILE_PAYLOAD" \
    "$API_BASE/securityProfilesV2/$PROFILE_ID?update_mask=description,profile_assessment_configs" >/dev/null
else
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$PROFILE_PAYLOAD" \
    "$API_BASE/securityProfilesV2?security_profile_v2_id=$PROFILE_ID" >/dev/null
fi

echo "Ensuring Security Monitoring Condition $MONITORING_ID exists..."
MONITORING_PAYLOAD=$(cat <<EOF
{
  "profile": "$PROFILE_ID",
  "scope": "$APIGEE_ENV",
  "include": {
    "resources": [
      {
        "type": "API_PROXY",
        "name": "$PROXY_NAME"
      }
    ]
  }
}
EOF
)
STATUS=$(curl -sS -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TOKEN" "$API_BASE/securityMonitoringConditions/$MONITORING_ID")
if [ "$STATUS" = "200" ]; then
  curl -fsS -X PATCH \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"include\":{\"resources\":[{\"type\":\"API_PROXY\",\"name\":\"$PROXY_NAME\"}]}}" \
    "$API_BASE/securityMonitoringConditions/$MONITORING_ID?update_mask=include" >/dev/null
else
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$MONITORING_PAYLOAD" \
    "$API_BASE/securityMonitoringConditions?security_monitoring_condition_id=$MONITORING_ID" >/dev/null
fi

echo "Ensuring proxy-scoped multi-condition Security Action $ACTION_ID exists..."
ACTION_PAYLOAD=$(cat <<EOF
{
  "description": "Flags documentation TEST-NET-3 IP range and ASN 64512 on advanced-api-security-demo only.",
  "state": "ENABLED",
  "ttl": "86400s",
  "apiProxies": ["$PROXY_NAME"],
  "flag": {
    "headers": [
      {
        "name": "X-Security-Flag",
        "value": "sample-test-net"
      }
    ]
  },
  "conditionConfig": {
    "ipAddressRanges": ["203.0.113.0/24"],
    "asns": ["64512"]
  }
}
EOF
)
STATUS=$(curl -sS -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TOKEN" "$API_BASE/environments/$APIGEE_ENV/securityActions/$ACTION_ID")
if [ "$STATUS" = "200" ]; then
  curl -fsS -X PATCH \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$ACTION_PAYLOAD" \
    "$API_BASE/environments/$APIGEE_ENV/securityActions/$ACTION_ID?update_mask=description,api_proxies,flag,condition_config,ttl" >/dev/null
else
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$ACTION_PAYLOAD" \
    "$API_BASE/environments/$APIGEE_ENV/securityActions?security_action_id=$ACTION_ID" >/dev/null
fi

echo "Ensuring Abuse Detection Security Feedback exclusion '$FEEDBACK_DISPLAY' exists..."
EXISTING_FEEDBACK=$(curl -fsS -H "Authorization: Bearer $TOKEN" "$API_BASE/securityFeedback" \
  | jq -r --arg dn "$FEEDBACK_DISPLAY" 'first(.securityFeedback[]? | select(.displayName == $dn) | .name) // empty')
if [ -z "$EXISTING_FEEDBACK" ]; then
  FEEDBACK_PAYLOAD=$(cat <<EOF
{
  "displayName": "$FEEDBACK_DISPLAY",
  "feedbackType": "EXCLUDED_DETECTION",
  "reason": "PENETRATION_TEST",
  "comment": "Sample RFC 5737 TEST-NET-3 exclusion for authorized security testing.",
  "feedbackContexts": [
    {
      "attribute": "ATTRIBUTE_IP_ADDRESS_RANGES",
      "values": ["203.0.113.0/24"]
    },
    {
      "attribute": "ATTRIBUTE_ENVIRONMENTS",
      "values": ["$APIGEE_ENV"]
    }
  ]
}
EOF
)
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "$FEEDBACK_PAYLOAD" \
    "$API_BASE/securityFeedback" >/dev/null
fi

echo ""
echo "Deployment complete."
echo "Endpoint: https://$APIGEE_HOST/v1/samples/advanced-api-security"
echo "Inspect proxy: https://console.cloud.google.com/apigee/proxies/$PROXY_NAME/develop/$REV?project=$PROJECT"
echo "Debug session: https://console.cloud.google.com/apigee/proxies/$PROXY_NAME/debug?project=$PROJECT"
echo "Risk Assessment UI: https://console.cloud.google.com/apigee/api-security/risk-assessment?project=$PROJECT"
echo "Security Actions UI: https://console.cloud.google.com/apigee/api-security/security-actions?project=$PROJECT"
echo ""
echo "Running verification tests..."
TOKEN="$TOKEN" API_KEY="$API_KEY" "$SCRIPT_DIR/test/smoke.sh"
