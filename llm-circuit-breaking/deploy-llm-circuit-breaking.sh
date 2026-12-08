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

for var in APIGEE_PROJECT PROJECT_P1 PROJECT_P2 REGION_P1 REGION_P2 APIGEE_ENV APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud curl jq awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="llm-circuit-breaking-v1"
APIGEE_API="https://apigee.googleapis.com/v1/organizations/${APIGEE_PROJECT}"

gcloud config set project "$APIGEE_PROJECT"

create_datacollector() {
  local dc_name="$1"
  local dc_desc="$2"
  local body_file="$3"
  local code
  code=$(curl -sS -o "$body_file" -w "%{http_code}" \
    -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    --data "$(jq -n --arg name "$dc_name" --arg desc "$dc_desc" '{name: $name, description: $desc, type: "STRING"}')" \
    "${APIGEE_API}/datacollectors")
  if [ "$code" = "200" ] || [ "$code" = "201" ]; then
    echo "Created Data Collector: $dc_name"
  elif [ "$code" = "409" ]; then
    echo "Data Collector $dc_name already exists."
  else
    echo "Failed to create Data Collector $dc_name (HTTP $code):" >&2
    cat "$body_file" >&2
    exit 1
  fi
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Deploying Apigee artifacts..."

echo "Creating Data Collectors..."
create_datacollector "dc_target_pool" "Target pool" "$TMP_DIR/dc1.json"
create_datacollector "dc_balanced_target_project" "Balanced target project" "$TMP_DIR/dc2.json"
create_datacollector "dc_balanced_target_region" "Balanced target region" "$TMP_DIR/dc3.json"

echo "Creating LLM Target Report..."
EXISTING_REPORT=$(curl -fsS \
  -H "Authorization: Bearer $TOKEN" \
  -H "Accept: application/json" \
  "${APIGEE_API}/reports?expand=true" \
  | jq -r 'first(.qualifier[]? | select(.displayName=="LLM Target Report") | .name) // empty')

if [ -n "$EXISTING_REPORT" ]; then
  echo "LLM Target Report already exists ($EXISTING_REPORT)."
else
  REPORT_CODE=$(curl -sS -o "$TMP_DIR/report.json" -w "%{http_code}" \
    -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Accept: application/json" \
    -H "Content-Type: application/json" \
    --data '{"name":"llm-target-report","displayName":"LLM Target Report","metrics":[{"name":"message_count","function":"sum"}],"dimensions":["apiproxy","dc_target_pool","dc_balanced_target_project","dc_balanced_target_region"],"filter":"(apiproxy like '\''llm-circuit-breaking-v1'\'')","properties":[{"value":[{}]}],"chartType":"line"}' \
    "${APIGEE_API}/reports")
  if [ "$REPORT_CODE" = "200" ] || [ "$REPORT_CODE" = "201" ]; then
    echo "Created LLM Target Report."
  elif [ "$REPORT_CODE" = "409" ]; then
    echo "LLM Target Report already exists."
  else
    echo "Failed to create LLM Target Report (HTTP $REPORT_CODE):" >&2
    cat "$TMP_DIR/report.json" >&2
    exit 1
  fi
fi

cp -R "$SCRIPT_DIR/features" "$TMP_DIR/features"
awk '
  function set_default(val) {
    print "    default: " val
  }
  { sub(/\r$/, "") }
  /^[[:space:]]*- name:[[:space:]]*ProjectP1[[:space:]]*$/ { param = "ProjectP1"; print; next }
  /^[[:space:]]*- name:[[:space:]]*ProjectP2[[:space:]]*$/ { param = "ProjectP2"; print; next }
  /^[[:space:]]*- name:[[:space:]]*RegionP1[[:space:]]*$/  { param = "RegionP1";  print; next }
  /^[[:space:]]*- name:[[:space:]]*RegionP2[[:space:]]*$/  { param = "RegionP2";  print; next }
  /^[[:space:]]*default:[[:space:]]*/ && param != "" {
    if (param == "ProjectP1") set_default(ENVIRON["PROJECT_P1"])
    else if (param == "ProjectP2") set_default(ENVIRON["PROJECT_P2"])
    else if (param == "RegionP1") set_default(ENVIRON["REGION_P1"])
    else if (param == "RegionP2") set_default(ENVIRON["REGION_P2"])
    param = ""
    next
  }
  { print }
' "$SCRIPT_DIR/template.yaml" >"$TMP_DIR/template.yaml"

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$APIGEE_PROJECT" \
  --from-template="$TMP_DIR/template.yaml" \
  --format="value(revision)")

gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$APIGEE_PROJECT" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to reach READY state..."
READY=false
attempts=0
while ((attempts < 60)); do
  STATE=$(gcloud apigee deployments describe "$REV" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$APIGEE_PROJECT" \
    --format="value(state)" 2>/dev/null || true)
  if [ "$STATE" = "READY" ]; then
    READY=true
    break
  elif [ "$STATE" = "ERROR" ] || [ "$STATE" = "FAILED" ]; then
    echo "Deployment of $PROXY_NAME revision $REV failed with state: $STATE." >&2
    exit 1
  fi
  sleep 2
  attempts=$((attempts + 1))
done

if [ "$READY" != "true" ]; then
  echo "Timed out waiting for $PROXY_NAME revision $REV to become READY." >&2
  exit 1
fi

echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo "You can now run ./test/smoke.sh or open the Colab notebook to test the sample."
echo " "
echo "Your PROJECT_ID is: $PROJECT_P1"
echo "Your LOCATION is: $REGION_P1"
echo "Your API_ENDPOINT is: https://$APIGEE_HOST/v1/samples/llm-circuit-breaking"
