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

for var in PROJECT_ID APIGEE_ENV APIGEE_HOST SERVICE_ACCOUNT_NAME VERTEXAI_REGION VERTEXAI_PROJECT_ID GEMINI_MODEL_ID HUGGINGFACE_TOKEN MISTRAL_APIKEY; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud jq curl awk; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

export PATH="$PATH:$HOME/.apigeecli/bin"
if ! command -v apigeecli >/dev/null 2>&1; then
  echo "Installing apigeecli..."
  curl -fsS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  export PATH="$PATH:$HOME/.apigeecli/bin"
fi

if [ -z "${TOKEN:-}" ]; then
  TOKEN=$(gcloud auth print-access-token 2>/dev/null || gcloud auth application-default print-access-token)
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="llm-routing-v1"
PRODUCT_NAME="llm-routing-product"
DEV_MONIKER="llm-routing-developer"
APP_NAME="llm-routing-app"
DEV_EMAIL="${DEV_MONIKER}@acme.com"
KVM_NAME="llm-routing-v1-modelprovider-config"
SA_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"

gcloud config set project "$PROJECT_ID"

echo "Checking service account $SA_EMAIL..."
if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT_ID" >/dev/null 2>&1; then
  echo "Service account $SA_EMAIL already exists."
else
  echo "Creating service account $SA_EMAIL..."
  gcloud iam service-accounts create "$SERVICE_ACCOUNT_NAME" \
    --project="$PROJECT_ID" \
    --display-name="For Apigee LLM Routing Example"
fi

echo "Granting least-privilege IAM roles to $SA_EMAIL..."
for role in roles/logging.logWriter roles/iam.serviceAccountUser; do
  gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="$role" \
    --condition=None \
    --quiet >/dev/null
done

gcloud projects add-iam-policy-binding "$VERTEXAI_PROJECT_ID" \
  --member="serviceAccount:${SA_EMAIL}" \
  --role="roles/aiplatform.user" \
  --condition=None \
  --quiet >/dev/null

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Configuring KVM $KVM_NAME..."
if apigeecli kvms list -e "$APIGEE_ENV" -o "$PROJECT_ID" --token "$TOKEN" --disable-check \
  | jq -e --arg kvm "$KVM_NAME" 'type == "array" and any(.[]; . == $kvm)' >/dev/null 2>&1; then
  echo "KVM $KVM_NAME already exists."
else
  KVM_FILE="$TMP_DIR/kvm-entries.json"
  jq \
    --arg mistral "$MISTRAL_APIKEY" \
    --arg hf "$HUGGINGFACE_TOKEN" \
    --arg region "$VERTEXAI_REGION" \
    --arg vproj "$VERTEXAI_PROJECT_ID" \
    '.keyValueEntries |= map(
      if .name == "google__targetUrl" then
        .value = ("https://" + $region + "-aiplatform.googleapis.com/v1/projects/" + $vproj + "/locations/" + $region + "/endpoints/openapi/chat/completions")
      elif .name == "huggingface__credential" then
        .value = $hf
      elif .name == "mistral__credential" then
        .value = $mistral
      else . end
    )' \
    "$SCRIPT_DIR/config/env__envname__${KVM_NAME}__kvmfile__0.json" >"$KVM_FILE"

  echo "Creating KVM $KVM_NAME in environment $APIGEE_ENV..."
  apigeecli kvms create -e "$APIGEE_ENV" -n "$KVM_NAME" -o "$PROJECT_ID" --token "$TOKEN" --disable-check
  echo "Importing entries into KVM $KVM_NAME..."
  apigeecli kvms entries import -e "$APIGEE_ENV" -m "$KVM_NAME" -f "$KVM_FILE" -o "$PROJECT_ID" --token "$TOKEN" --disable-check
fi

if [ "$PROJECT_ID" != "$VERTEXAI_PROJECT_ID" ]; then
  echo "Waiting briefly for cross-project IAM propagation..."
  sleep 8
fi

cp -R "$SCRIPT_DIR/features" "$TMP_DIR/features"
awk '
  { sub(/\r$/, "") }
  /^[[:space:]]*-[[:space:]]*name:[[:space:]]*ApigeeHost[[:space:]]*$/ { param = "ApigeeHost"; print; next }
  /^[[:space:]]*default:[[:space:]]*/ && param == "ApigeeHost" {
    print "    default: " ENVIRON["APIGEE_HOST"]
    param = ""
    next
  }
  { print }
' "$SCRIPT_DIR/template.yaml" >"$TMP_DIR/template.yaml"

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$PROJECT_ID" \
  --from-template="$TMP_DIR/template.yaml" \
  --format="value(revision)")

gcloud beta apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT_ID" \
  --service-account="$SA_EMAIL" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to reach READY state..."
READY=false
attempts=0
while ((attempts < 60)); do
  STATE=$(gcloud apigee deployments describe "$REV" \
    --api="$PROXY_NAME" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT_ID" \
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

echo "Provisioning API Product, Developer, and App..."
if apigeecli products get -n "$PRODUCT_NAME" -o "$PROJECT_ID" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "API Product $PRODUCT_NAME already exists."
else
  apigeecli products create \
    --name "$PRODUCT_NAME" \
    --display-name "$PRODUCT_NAME" \
    --opgrp "$SCRIPT_DIR/config/llm-routing-product-ops.json" \
    --envs "$APIGEE_ENV" \
    --approval auto \
    --org "$PROJECT_ID" \
    --token "$TOKEN" \
    --disable-check
fi

if apigeecli developers get -n "$DEV_EMAIL" -o "$PROJECT_ID" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Developer $DEV_EMAIL already exists."
else
  apigeecli developers create \
    --user "$DEV_MONIKER" \
    --email "$DEV_EMAIL" \
    --first "LLM Routing" \
    --last "Developer" \
    --org "$PROJECT_ID" \
    --token "$TOKEN" \
    --disable-check
fi

if apigeecli apps get -n "$APP_NAME" -o "$PROJECT_ID" --token "$TOKEN" --disable-check 2>/dev/null \
  | jq -e --arg app "$APP_NAME" 'type == "array" and any(.[]; .name == $app)' >/dev/null 2>&1; then
  echo "App $APP_NAME already exists."
else
  apigeecli apps create \
    --name "$APP_NAME" \
    --email "$DEV_EMAIL" \
    --prods "$PRODUCT_NAME" \
    --org "$PROJECT_ID" \
    --token "$TOKEN" \
    --disable-check
fi

APIKEY=$(apigeecli apps get -n "$APP_NAME" -o "$PROJECT_ID" --token "$TOKEN" --disable-check \
  | jq -r 'if type == "array" then (.[0].credentials[0].consumerKey // empty) else empty end')
if [ -z "$APIKEY" ]; then
  echo "Failed to resolve API key for app $APP_NAME." >&2
  exit 1
fi
PROXY_URL="https://${APIGEE_HOST%/}/v1/samples/llm-routing"

echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Your Proxy URL is: $PROXY_URL"
echo "Your API Key is: $APIKEY"
echo " "
echo "Export this variable to run curl or ./test/smoke.sh:"
echo "  export APIKEY=$APIKEY"
echo " "
echo "Test Gemini via curl:"
echo "curl --location \"${PROXY_URL}/chat/completions\" \\"
echo "  --header \"Content-Type: application/json\" \\"
echo "  --header \"x-llm-provider: google\" \\"
echo "  --header \"x-logpayload: false\" \\"
echo "  --header \"x-apikey: \$APIKEY\" \\"
echo "  --data '{\"model\":\"google/${GEMINI_MODEL_ID}\",\"messages\":[{\"role\":\"user\",\"content\":[{\"type\":\"text\",\"text\":\"Suggest three names for a flower shop.\"}]}],\"stream\":false}'"
