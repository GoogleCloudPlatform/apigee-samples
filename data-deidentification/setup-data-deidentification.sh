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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="data-deidentification"
DLP_BASE="https://dlp.googleapis.com"
SA_NAME_PREFIX="samples-data-deid-"

gcloud config set project "$PROJECT"

echo "Checking required Google Cloud APIs..."
ENABLED_APIS=$(gcloud services list --enabled --project="$PROJECT" --format="value(config.name)")
MISSING_APIS=()
for api in iam.googleapis.com dlp.googleapis.com; do
  if ! printf '%s\n' "$ENABLED_APIS" | grep -Fxq "$api"; then
    MISSING_APIS+=("$api")
  fi
done
if [ "${#MISSING_APIS[@]}" -gt 0 ]; then
  echo "Enabling missing APIs: ${MISSING_APIS[*]}..."
  gcloud services enable "${MISSING_APIS[@]}" --project="$PROJECT"
fi

# Prefer ADC token for direct REST calls to dlp.googleapis.com (compatible with CBA-enforced orgs),
# falling back to the active gcloud user token when ADC is not configured.
TOKEN="${APIGEE_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

SA_EMAIL=$(gcloud iam service-accounts list \
  --project="$PROJECT" \
  --filter="email~^${SA_NAME_PREFIX}" \
  --format="value(email)" \
  --limit=1)

if [ -z "$SA_EMAIL" ]; then
  RAND_HEX=$(od -An -tx1 -N3 /dev/urandom | tr -d ' \n')
  SA_NAME="${SA_NAME_PREFIX}${RAND_HEX}"
  SA_EMAIL="${SA_NAME}@${PROJECT}.iam.gserviceaccount.com"
  echo "Creating service account $SA_EMAIL..."
  gcloud iam service-accounts create "$SA_NAME" \
    --project="$PROJECT" \
    --display-name="Apigee Data De-Identification Sample"
else
  echo "Reusing existing service account $SA_EMAIL..."
fi

bind_project_role() {
  local role="$1"
  local attempts=0
  while ((attempts < 12)); do
    if gcloud projects add-iam-policy-binding "$PROJECT" \
      --member="serviceAccount:${SA_EMAIL}" \
      --role="$role" \
      --condition=None >/dev/null 2>&1; then
      return 0
    fi
    echo "Waiting for service account propagation before binding $role..."
    sleep 5
    attempts=$((attempts + 1))
  done
  echo "Failed to bind $role to $SA_EMAIL." >&2
  exit 1
}

echo "Granting DLP roles to $SA_EMAIL..."
bind_project_role "roles/dlp.deidentifyTemplatesReader"
bind_project_role "roles/dlp.user"

WHOAMI=$(gcloud auth list --filter="status:ACTIVE" --format="value(account)" --limit=1)
if [ -n "$WHOAMI" ]; then
  echo "Granting roles/iam.serviceAccountUser on $SA_EMAIL to $WHOAMI..."
  attempts=0
  sa_user_bound=false
  while ((attempts < 12)); do
    if gcloud iam service-accounts add-iam-policy-binding "$SA_EMAIL" \
      --project="$PROJECT" \
      --member="user:${WHOAMI}" \
      --role="roles/iam.serviceAccountUser" >/dev/null 2>&1; then
      sa_user_bound=true
      break
    fi
    sleep 5
    attempts=$((attempts + 1))
  done
  if [ "$sa_user_bound" != "true" ]; then
    echo "Failed to grant roles/iam.serviceAccountUser on $SA_EMAIL." >&2
    exit 1
  fi
fi

list_deid_templates() {
  curl -fsS \
    -H "Authorization: Bearer $TOKEN" \
    -H "x-goog-user-project: $PROJECT" \
    "${DLP_BASE}/v2/projects/${PROJECT}/deidentifyTemplates"
}

ensure_deid_template() {
  local file_stem="$1"
  local template_file="$SCRIPT_DIR/configuration-data/${file_stem}.json"
  if [ ! -f "$template_file" ]; then
    echo "Missing template definition file: $template_file" >&2
    exit 1
  fi
  local target_desc
  target_desc=$(jq -r '.deidentifyTemplate.description' "$template_file")
  local existing_name
  existing_name=$(list_deid_templates | jq -r --arg d "$target_desc" 'if type == "object" then first((.deidentifyTemplates // [])[] | select(.description == $d) | .name) // empty else empty end')
  if [ -n "$existing_name" ]; then
    echo "Reusing existing DLP template: $existing_name" >&2
    echo "$existing_name"
    return 0
  fi
  local created_name
  created_name=$(curl -fsS -X POST \
    -H "Authorization: Bearer $TOKEN" \
    -H "x-goog-user-project: $PROJECT" \
    -H "Content-Type: application/json" \
    -d @"$template_file" \
    "${DLP_BASE}/v2/projects/${PROJECT}/deidentifyTemplates" | jq -r '.name // empty')
  if [ -z "$created_name" ]; then
    echo "Failed to create DLP template from $template_file." >&2
    exit 1
  fi
  echo "Created DLP template: $created_name" >&2
  echo "$created_name"
}

echo "Ensuring Cloud DLP de-identification templates exist..."
TMPL1=$(ensure_deid_template "template-1-URL-Phone-Email")
TMPL2=$(ensure_deid_template "template-2-just-Email")

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
cp -r "$SCRIPT_DIR/features" "$TMP_DIR/features"
awk -v proj="$PROJECT" -v t1="$TMPL1" -v t2="$TMPL2" '
  { sub(/\r$/, "") }
  /^[[:space:]]*-[[:space:]]*name:[[:space:]]*ProjectId[[:space:]]*$/ { in_param = "proj"; print; next }
  /^[[:space:]]*-[[:space:]]*name:[[:space:]]*DeidentifyTemplate1[[:space:]]*$/ { in_param = "t1"; print; next }
  /^[[:space:]]*-[[:space:]]*name:[[:space:]]*DeidentifyTemplate2[[:space:]]*$/ { in_param = "t2"; print; next }
  in_param == "proj" && /^[[:space:]]*default:/ {
    match($0, /^[[:space:]]*/)
    print substr($0, 1, RLENGTH) "default: " proj
    in_param = ""
    next
  }
  in_param == "t1" && /^[[:space:]]*default:/ {
    match($0, /^[[:space:]]*/)
    print substr($0, 1, RLENGTH) "default: " t1
    in_param = ""
    next
  }
  in_param == "t2" && /^[[:space:]]*default:/ {
    match($0, /^[[:space:]]*/)
    print substr($0, 1, RLENGTH) "default: " t2
    in_param = ""
    next
  }
  { print }
' "$SCRIPT_DIR/template.yaml" >"$TMP_DIR/template.yaml"

echo "Importing and deploying $PROXY_NAME from Apigee Feature Template..."
REV=$(gcloud apigee apis import "$PROXY_NAME" \
  --organization="$PROJECT" \
  --from-template="$TMP_DIR/template.yaml" \
  --format="value(revision)")

gcloud apigee apis deploy "$REV" \
  --api="$PROXY_NAME" \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --service-account="$SA_EMAIL" \
  --override

echo "Waiting for $PROXY_NAME revision $REV to reach READY state..."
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

export SAMPLE_PROXY_BASEPATH="/v1/samples/$PROXY_NAME"

"$SCRIPT_DIR/test/smoke.sh"

echo " "
echo "All the sample artifacts are successfully provisioned and deployed."
echo " "
echo "To test the API manually, invoke requests like:"
echo " "
echo "curl -i -X POST \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/mask-xml\" -H \"Content-Type: application/xml\" -d @example-input.xml"
echo "curl -i -X POST \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/mask-xml?justemail=true\" -H \"Content-Type: application/xml\" -d @example-input.xml"
echo "curl -i -X POST \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/mask-json\" -H \"Content-Type: application/json\" -d @example-input.json"
echo "curl -i -X POST \"https://${APIGEE_HOST%/}${SAMPLE_PROXY_BASEPATH}/mask-json?justemail=true\" -H \"Content-Type: application/json\" -d @example-input.json"
echo " "
