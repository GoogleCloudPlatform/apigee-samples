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

for var in PROJECT_ID APIGEE_ENV APIGEE_HOST SERVICE_ACCOUNT_NAME MODEL_ARMOR_REGION MODEL_ARMOR_TEMPLATE_ID; do
  val="${!var:-}"
  if [ -z "$val" ] || [[ "$val" == \<*\> ]]; then
    echo "Variable $var is not set (edit env.sh and replace placeholders first)." >&2
    exit 1
  fi
done

for cmd in gcloud curl jq python3; do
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
  curl -fsSL https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="llm-sse-security"
KVM_NAME="llm-sse-security-config"
DATA_COLLECTOR_NAME="dc_sse_verified_events"
PRODUCT_NAME="llm-sse-security-product"
DEV_MONIKER="llm-sse-security-developer"
DEV_EMAIL="${DEV_MONIKER}@acme.com"
APP_NAME="llm-sse-security-app"
SA_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
TEMPLATE_RESOURCE="projects/${PROJECT_ID}/locations/${MODEL_ARMOR_REGION}/templates/${MODEL_ARMOR_TEMPLATE_ID}"

gcloud config set project "$PROJECT_ID"

echo "Ensuring Service Account $SA_EMAIL exists..."
if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT_ID" --quiet >/dev/null 2>&1; then
  echo "Service Account $SA_EMAIL already exists."
else
  gcloud iam service-accounts create "$SERVICE_ACCOUNT_NAME" \
    --description="For Apigee LLM SSE Security Example" \
    --display-name="$SERVICE_ACCOUNT_NAME" \
    --project="$PROJECT_ID"
  echo "Waiting for Service Account propagation..."
  sleep 10
fi

for role in "roles/aiplatform.user" "roles/modelarmor.user" "roles/iam.serviceAccountUser"; do
  gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="$role" \
    --condition=None \
    --quiet >/dev/null
done

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Ensuring DataCollector $DATA_COLLECTOR_NAME exists..."
DC_STATUS=$(curl -sS -o /dev/null -w "%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "https://apigee.googleapis.com/v1/organizations/$PROJECT_ID/datacollectors/$DATA_COLLECTOR_NAME" || true)
DC_STATUS="${DC_STATUS:-000}"
if [ "$DC_STATUS" = "200" ]; then
  echo "DataCollector $DATA_COLLECTOR_NAME already exists."
else
  curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"name\":\"$DATA_COLLECTOR_NAME\",\"description\":\"Output candidate tokens captured on verified SSE events\",\"type\":\"INTEGER\"}" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT_ID/datacollectors" >/dev/null
fi

echo "Ensuring KVM $KVM_NAME is configured in environment $APIGEE_ENV..."
if apigeecli kvms list -e "$APIGEE_ENV" -o "$PROJECT_ID" -t "$TOKEN" --disable-check | jq -e --arg k "$KVM_NAME" 'any(. == $k)' >/dev/null 2>&1; then
  echo "KVM $KVM_NAME already exists; updating modelArmorTemplate entry..."
  if apigeecli kvms entries list -m "$KVM_NAME" -e "$APIGEE_ENV" -o "$PROJECT_ID" -t "$TOKEN" --disable-check | jq -e '.keyValueEntries // [] | any(.name == "modelArmorTemplate")' >/dev/null 2>&1; then
    apigeecli kvms entries update -m "$KVM_NAME" -k modelArmorTemplate -l "$TEMPLATE_RESOURCE" -e "$APIGEE_ENV" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null
  else
    apigeecli kvms entries create -m "$KVM_NAME" -k modelArmorTemplate -l "$TEMPLATE_RESOURCE" -e "$APIGEE_ENV" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null
  fi
else
  KVM_FILE="$TMP_DIR/env__${APIGEE_ENV}__${KVM_NAME}__kvmfile__0.json"
  jq --arg tpl "$TEMPLATE_RESOURCE" \
    '.keyValueEntries |= map(if .name == "modelArmorTemplate" then .value = $tpl else . end)' \
    "$SCRIPT_DIR/config/env__envname__${KVM_NAME}__kvmfile__0.json" >"$KVM_FILE"
  apigeecli kvms import -f "$KVM_FILE" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null 2>&1
fi

echo "Importing Apigee proxy $PROXY_NAME from feature template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --from-template="$SCRIPT_DIR/template.yaml" \
  --organization="$PROJECT_ID" \
  --format="value(revision)")

if [ -z "$REV" ]; then
  echo "Failed to import proxy $PROXY_NAME from template." >&2
  exit 1
fi

# Ensure EventFlow <KeepAlive> and <ErrorEvent> elements are present in the target endpoint
# so long-running SSE streams emit heartbeats and fail-closed blocks send a structured SSE error event.
curl -fsS -H "Authorization: Bearer $TOKEN" \
  "https://apigee.googleapis.com/v1/organizations/$PROJECT_ID/apis/$PROXY_NAME/revisions/$REV?format=bundle" \
  -o "$TMP_DIR/imported.zip"

NEEDS_PATCH=$(
  python3 - "$TMP_DIR/imported.zip" "$TMP_DIR/patched.zip" <<'PY'
import sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
target_xml = "apiproxy/targets/default.xml"
patched = False
with zipfile.ZipFile(src, "r") as zin, zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        data = zin.read(item.filename)
        if item.filename == target_xml:
            text = data.decode("utf-8")
            if "<KeepAlive" not in text and "<ErrorEvent" not in text and "</Response></EventFlow>" in text:
                inject = (
                    '<KeepAlive interval="15">: keep-alive</KeepAlive>'
                    '<ErrorEvent>event: error\n'
                    'data: {"error":{"code":403,"message":"Stream halted by Model Armor continuous response protection."}}'
                    '</ErrorEvent>'
                    '</Response></EventFlow>'
                )
                text = text.replace("</Response></EventFlow>", inject, 1)
                data = text.encode("utf-8")
                patched = True
            elif "<KeepAlive" not in text and "<ErrorEvent" not in text and "</EventFlow>" in text:
                idx = text.rfind("</Response>", 0, text.find("</EventFlow>"))
                if idx != -1:
                    inject = (
                        '\n      <KeepAlive interval="15">: keep-alive</KeepAlive>'
                        '\n      <ErrorEvent>event: error\n'
                        'data: {"error":{"code":403,"message":"Stream halted by Model Armor continuous response protection."}}'
                        '</ErrorEvent>\n    '
                    )
                    text = text[:idx] + inject + text[idx:]
                    data = text.encode("utf-8")
                    patched = True
        zout.writestr(item, data)
print("true" if patched else "false")
PY
)

if [ "$NEEDS_PATCH" = "true" ]; then
  echo "Applying EventFlow KeepAlive and ErrorEvent controls to TargetEndpoint..."
  OLD_REV="$REV"
  REV=$(curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -F "file=@$TMP_DIR/patched.zip" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT_ID/apis?name=$PROXY_NAME&action=import" |
    jq -r '.revision')
  curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" \
    "https://apigee.googleapis.com/v1/organizations/$PROJECT_ID/apis/$PROXY_NAME/revisions/$OLD_REV" >/dev/null 2>&1 || true
fi

echo "Deploying $PROXY_NAME revision $REV to environment $APIGEE_ENV with service account $SA_EMAIL..."
gcloud beta apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT_ID" \
  --service-account="$SA_EMAIL" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to become READY..."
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
if apigeecli products get -n "$PRODUCT_NAME" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "API Product $PRODUCT_NAME already exists."
else
  apigeecli products create \
    --name "$PRODUCT_NAME" \
    --display-name "$PRODUCT_NAME" \
    --opgrp "$SCRIPT_DIR/config/${PRODUCT_NAME}-ops.json" \
    --envs "$APIGEE_ENV" \
    --approval auto \
    --org "$PROJECT_ID" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

echo "Ensuring Developer $DEV_EMAIL exists..."
if apigeecli developers get -n "$DEV_EMAIL" -o "$PROJECT_ID" -t "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Developer $DEV_EMAIL already exists."
else
  apigeecli developers create \
    --user "$DEV_MONIKER" \
    --email "$DEV_EMAIL" \
    --first "LLM SSE Security" \
    --last "Sample User" \
    --org "$PROJECT_ID" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

echo "Ensuring App $APP_NAME exists..."
if apigeecli apps get -n "$APP_NAME" -o "$PROJECT_ID" -t "$TOKEN" --disable-check 2>/dev/null | jq -e --arg a "$APP_NAME" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
  echo "App $APP_NAME already exists."
else
  apigeecli apps create \
    --name "$APP_NAME" \
    --email "$DEV_EMAIL" \
    --prods "$PRODUCT_NAME" \
    --callback "https://example.com/callback" \
    --org "$PROJECT_ID" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

APIKEY=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT_ID" --token "$TOKEN" --disable-check 2>/dev/null | jq -r 'if type == "array" then first(.[0].credentials[]?.consumerKey) // empty else empty end')
if [ -z "$APIKEY" ]; then
  echo "Failed to retrieve API key for app $APP_NAME." >&2
  exit 1
fi

PROXY_URL="${APIGEE_HOST%/}/v1/samples/llm-sse-security"

echo ""
echo "All Apigee artifacts are successfully deployed!"
echo ""
echo "  Proxy URL:         https://$PROXY_URL"
echo "  API Key:           $APIKEY"
echo "  Apigee Debug UI:   https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT_ID}"
echo "  Apigee Develop UI: https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/develop/${REV}?project=${PROJECT_ID}"
echo ""
echo "Export the key in your shell to run ./test/smoke.sh or manual curl tests:"
echo "  export APIKEY=$APIKEY"
echo ""
echo "Safe SSE streaming example:"
echo "curl --no-buffer --location \"https://$PROXY_URL/v1/projects/$PROJECT_ID/locations/${MODEL_ARMOR_REGION}/publishers/google/models/gemini-2.5-flash:streamGenerateContent?alt=sse\" \\"
echo "  --header \"Content-Type: application/json\" \\"
echo "  --header \"x-apikey: \$APIKEY\" \\"
echo "  --data '{\"contents\":[{\"role\":\"user\",\"parts\":[{\"text\":\"Suggest a name for a flower shop.\"}]}],\"generationConfig\":{\"candidateCount\":1}}'"
echo ""
echo "You can now run ./test/smoke.sh or go back to the Colab notebook."
echo "Your PROJECT_ID is: $PROJECT_ID"
echo "Your APIGEE_HOST is: $APIGEE_HOST"
echo "Your APIKEY is: $APIKEY"
