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

if [ -z "${PROJECT:-}" ] || [ -z "${APIGEE_ENV:-}" ] || [ -z "${APIGEE_HOST:-}" ] || [ -z "${API_KEY:-}" ]; then
  echo "PROJECT, APIGEE_ENV, APIGEE_HOST, and API_KEY must be set." >&2
  exit 1
fi

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

API_BASE="https://apigee.googleapis.com/v1/organizations/$PROJECT"
PROXY_NAME="advanced-api-security-demo"
PROFILE_ID="sample-ai-and-api-posture"
MONITORING_ID="sample-security-monitoring"
ACTION_ID="sample-ip-asn-flag-action"
FEEDBACK_DISPLAY="sample-pentest-exclusion"
TMP_BODY="$(mktemp)"
trap 'rm -f "$TMP_BODY"' EXIT

echo "1. Verify demo proxy rejects unauthenticated requests (401)..."
STATUS=$(curl -sS -o "$TMP_BODY" -w "%{http_code}" "https://$APIGEE_HOST/v1/samples/advanced-api-security" 2>/dev/null || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "401" ]; then
  echo "FAIL: Expected 401 without API key, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
echo "   PASS (HTTP 401)"

echo "2. Verify demo proxy accepts authorized requests (200)..."
STATUS=$(curl -sS -o "$TMP_BODY" -w "%{http_code}" -H "x-apikey: $API_KEY" "https://$APIGEE_HOST/v1/samples/advanced-api-security" 2>/dev/null || true)
STATUS="${STATUS:-000}"
if [ "$STATUS" != "200" ]; then
  echo "FAIL: Expected 200 with API key, got $STATUS: $(cat "$TMP_BODY")" >&2
  exit 1
fi
jq -e '.status == "ok"' "$TMP_BODY" >/dev/null
echo "   PASS (HTTP 200)"

echo "3. Verify Risk Assessment v2 custom profile and batchCompute scoring..."
curl -fsS -H "Authorization: Bearer $TOKEN" "$API_BASE/securityProfilesV2/$PROFILE_ID" | jq -e '.profileAssessmentConfigs["sanitize-user-prompt-policy-check"]' >/dev/null
BATCH_RESP=$(curl -fsS -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"profile\":\"$PROFILE_ID\",\"scope\":\"$APIGEE_ENV\",\"include\":{\"resources\":[{\"type\":\"API_PROXY\",\"name\":\"$PROXY_NAME\"}]}}" \
  "$API_BASE/securityAssessmentResults:batchCompute")
echo "$BATCH_RESP" | jq -e --arg p "$PROXY_NAME" 'first(.securityAssessmentResults[]? | select(.resource.name == $p)) | type == "object"' >/dev/null
SEVERITY=$(echo "$BATCH_RESP" | jq -r --arg p "$PROXY_NAME" '(first(.securityAssessmentResults[]? | select(.resource.name == $p)) // {}) | if type == "object" then .scoringResult.severity // "COMPUTED" else "COMPUTED" end')
echo "   PASS (profile verified; batchCompute severity: $SEVERITY)"

echo "4. Verify Security Monitoring Condition is active..."
curl -fsS -H "Authorization: Bearer $TOKEN" "$API_BASE/securityMonitoringConditions/$MONITORING_ID" \
  | jq -e --arg p "$PROFILE_ID" '.profile == $p' >/dev/null
echo "   PASS (monitoring condition verified)"

echo "5. Verify multi-condition Security Action disable/enable lifecycle..."
curl -fsS -H "Authorization: Bearer $TOKEN" "$API_BASE/environments/$APIGEE_ENV/securityActions/$ACTION_ID" \
  | jq -e '.state == "ENABLED" and (.conditionConfig.ipAddressRanges | length == 1) and (.conditionConfig.asns | length == 1)' >/dev/null
curl -fsS -X POST -H "Authorization: Bearer $TOKEN" "$API_BASE/environments/$APIGEE_ENV/securityActions/$ACTION_ID:disable" \
  | jq -e '.state == "DISABLED"' >/dev/null
curl -fsS -X POST -H "Authorization: Bearer $TOKEN" "$API_BASE/environments/$APIGEE_ENV/securityActions/$ACTION_ID:enable" \
  | jq -e '.state == "ENABLED"' >/dev/null
echo "   PASS (ENABLED -> DISABLED -> ENABLED verified)"

echo "6. Verify Abuse Detection Security Feedback exclusion list..."
curl -fsS -H "Authorization: Bearer $TOKEN" "$API_BASE/securityFeedback" \
  | jq -e --arg dn "$FEEDBACK_DISPLAY" '.securityFeedback[] | select(.displayName == $dn and .feedbackType == "EXCLUDED_DETECTION")' >/dev/null
echo "   PASS (security feedback verified)"

echo "All advanced-api-security-actions-and-risk tests passed."
