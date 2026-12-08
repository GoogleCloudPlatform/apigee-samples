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

for var in APIGEE_PROJECT REGION_P1; do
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

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

PROXY_NAME="llm-circuit-breaking-v1"
APIGEE_API="https://apigee.googleapis.com/v1/organizations/${APIGEE_PROJECT}"

gcloud config set project "$APIGEE_PROJECT"

if gcloud apigee apis describe "$PROXY_NAME" --organization="$APIGEE_PROJECT" >/dev/null 2>&1; then
  echo "Checking active deployments for $PROXY_NAME..."
  DEPLOYMENTS=$(gcloud apigee deployments list \
    --api="$PROXY_NAME" \
    --organization="$APIGEE_PROJECT" \
    --format="csv[no-heading](environment,revision)" 2>/dev/null || true)
  if [ -n "$DEPLOYMENTS" ]; then
    while IFS=, read -r env rev; do
      if [ -n "$env" ] && [ -n "$rev" ]; then
        echo "Undeploying $PROXY_NAME revision $rev from environment $env..."
        gcloud apigee apis undeploy "$rev" \
          --api="$PROXY_NAME" \
          --environment="$env" \
          --organization="$APIGEE_PROJECT"
      fi
    done <<<"$DEPLOYMENTS"
  fi
  echo "Deleting proxy $PROXY_NAME..."
  gcloud apigee apis delete "$PROXY_NAME" --organization="$APIGEE_PROJECT" --quiet
else
  echo "Proxy $PROXY_NAME does not exist."
fi

echo "Deleting LLM Target Report..."
REPORT_NAMES=$(curl -fsS \
  -H "Authorization: Bearer $TOKEN" \
  -H "Accept: application/json" \
  "${APIGEE_API}/reports?expand=true" \
  | jq -r '.qualifier[]? | select(.displayName=="LLM Target Report") | .name' || true)

if [ -n "$REPORT_NAMES" ]; then
  while IFS= read -r report_name; do
    if [ -n "$report_name" ]; then
      echo "Deleting report $report_name..."
      rep_code=$(curl -sS -o /dev/null -w "%{http_code}" \
        -X DELETE \
        -H "Authorization: Bearer $TOKEN" \
        -H "Accept: application/json" \
        "${APIGEE_API}/reports/${report_name}")
      if [ "$rep_code" = "200" ] || [ "$rep_code" = "204" ]; then
        echo "Deleted report: $report_name"
      elif [ "$rep_code" = "404" ]; then
        echo "Report $report_name does not exist."
      else
        echo "Warning: deleting report $report_name returned HTTP $rep_code" >&2
      fi
    fi
  done <<<"$REPORT_NAMES"
else
  echo "LLM Target Report does not exist."
fi

echo "Deleting Data Collectors..."
for dc_name in dc_target_pool dc_balanced_target_project dc_balanced_target_region; do
  code=$(curl -sS -o /dev/null -w "%{http_code}" \
    -X DELETE \
    -H "Authorization: Bearer $TOKEN" \
    "${APIGEE_API}/datacollectors/${dc_name}")
  if [ "$code" = "200" ] || [ "$code" = "204" ]; then
    echo "Deleted Data Collector: $dc_name"
  elif [ "$code" = "404" ]; then
    echo "Data Collector $dc_name does not exist."
  else
    echo "Warning: deleting Data Collector $dc_name returned HTTP $code" >&2
  fi
done

echo "Checking Cloud Tasks queue ai-queue..."
if gcloud tasks queues describe ai-queue --location="$REGION_P1" --project="$APIGEE_PROJECT" >/dev/null 2>&1; then
  echo "Deleting Task Queue ai-queue..."
  gcloud tasks queues delete ai-queue --location="$REGION_P1" --project="$APIGEE_PROJECT" --quiet
else
  echo "Task Queue ai-queue does not exist."
fi

echo "Cleanup complete!"
