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

if [ -z "${APIGEE_ENV:-}" ]; then
  echo "No APIGEE_ENV variable set" >&2
  exit 1
fi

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

echo "Deleting Abuse Detection Security Feedback entries named '$FEEDBACK_DISPLAY'..."
FEEDBACK_NAMES=$(curl -sS -H "Authorization: Bearer $TOKEN" "$API_BASE/securityFeedback" \
  | jq -r --arg dn "$FEEDBACK_DISPLAY" '.securityFeedback[]? | select(.displayName == $dn) | .name' || true)
for fb_name in $FEEDBACK_NAMES; do
  curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" "https://apigee.googleapis.com/v1/$fb_name" >/dev/null 2>&1 || true
done

echo "Deleting Security Action $ACTION_ID..."
curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" "$API_BASE/environments/$APIGEE_ENV/securityActions/$ACTION_ID" >/dev/null 2>&1 || true

echo "Deleting Security Monitoring Condition $MONITORING_ID..."
curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" "$API_BASE/securityMonitoringConditions/$MONITORING_ID" >/dev/null 2>&1 || true

echo "Deleting Security Profile v2 $PROFILE_ID..."
curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" "$API_BASE/securityProfilesV2/$PROFILE_ID" >/dev/null 2>&1 || true

DEV_ID=$(apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null | jq -r '.developerId // empty' || true)
if [ -n "$DEV_ID" ]; then
  echo "Deleting Developer App $APP_NAME..."
  apigeecli apps delete --id "$DEV_ID" --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1 || true
  echo "Deleting Developer $DEV_EMAIL..."
  apigeecli developers delete --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1 || true
fi

echo "Deleting API Product $PRODUCT_NAME..."
apigeecli products delete --name "$PRODUCT_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1 || true

echo "Undeploying $PROXY_NAME from environment $APIGEE_ENV..."
DEPLOYED_REVS=$(gcloud apigee deployments list \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --format="value(revision)" 2>/dev/null || true)

for rev in $DEPLOYED_REVS; do
  gcloud apigee apis undeploy "$rev" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT" || true
done

echo "Deleting API Proxy $PROXY_NAME..."
apigeecli apis delete --name "$PROXY_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1 || true

echo "Cleanup complete."
