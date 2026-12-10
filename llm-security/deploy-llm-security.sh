#!/bin/bash

# Copyright 2024-2026 Google LLC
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

check_shell_variables() {
  local MISSING_ENV_VARS=()
  for var_name in "$@"; do
    if [[ -z "${!var_name:-}" ]]; then
      MISSING_ENV_VARS+=("$var_name")
    fi
  done

  if [[ ${#MISSING_ENV_VARS[@]} -ne 0 ]]; then
    printf -v joined '%s,' "${MISSING_ENV_VARS[@]}"
    printf "You must set these environment variables: %s\n" "${joined%,}"
    exit 1
  fi
}

check_required_commands() {
  local missing=()
  for cmd in "$@"; do
    if ! command -v "$cmd" &>/dev/null; then
      missing+=("$cmd")
    fi
  done
  if [[ ${#missing[@]} -ne 0 ]]; then
    printf -v joined '%s,' "${missing[@]}"
    printf "\n\nThese commands are missing; they must be available on path: %s\nExiting.\n" "${joined%,}"
    exit 1
  fi
}

insure_apigeecli() {
  if [[ ! -f $HOME/.apigeecli/bin/apigeecli ]]; then
    echo "Installing apigeecli"
    curl -s https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  fi
  export PATH=$PATH:$HOME/.apigeecli/bin
}

is_role_present() {
  local search_role="$1"
  local -n role_array="$2"
  for element in "${role_array[@]}"; do
    if [[ "${element}" == "${search_role}" ]]; then
      return 0
    fi
  done
  return 1
}

get_sa_roles() {
  local sa_email="$1" project="$2" collected_roles=() LINE
  local -n ref_array="$3"
  while IFS= read -r LINE; do
    collected_roles+=("$LINE")
  done < <(gcloud projects get-iam-policy "${project}" \
    --flatten="bindings[].members" \
    --filter="bindings.members:${sa_email}" \
    --format="value(bindings.role)" 2>/dev/null)
  # shellcheck disable=SC2034
  ref_array=("${collected_roles[@]}")
}

add_roles_to_service_account() {
  # shellcheck disable=SC2034
  local sa_email="$1" project="$2" roles_var="$3" current_roles role
  declare -n reqd_roles="$roles_var"
  get_sa_roles "$sa_email" "$project" "current_roles"
  for role in "${reqd_roles[@]}"; do
    printf "\nChecking for '%s' role....\n" "${role}"
    if ! is_role_present "${role}" "current_roles"; then
      printf "Adding role '%s' for SA '%s'....\n" "${role}" "${sa_email}"
      gcloud projects add-iam-policy-binding "${project}" \
        --member="serviceAccount:${sa_email}" \
        --role="$role" --quiet >/dev/null
    else
      printf "Role '%s' is already applied to the service account.\n" "${role}"
    fi
  done
}

get_sedi_args() {
  # shellcheck disable=SC2178
  local -n ref_array="$1"
  local args=("-i")
  if [[ "$(uname)" == "Darwin" ]]; then
    args=("-i" "")
  fi
  # shellcheck disable=SC2034
  ref_array=("${args[@]}")
}

create_service_account_if_necessary() {
  local sa_shortname="$1" project="$2" display_name="$3" sa_email sa_args=("")
  if [[ -n "$display_name" ]]; then
    sa_args=("--display-name" "$display_name")
  fi
  sa_email="${sa_shortname}@${project}.iam.gserviceaccount.com"
  printf "Checking Service Account %s ...\n" "$sa_email"
  if gcloud iam service-accounts describe "${sa_email}" --project "$project" --quiet &>/dev/null; then
    printf "The service account %s already exists.\n" "$sa_email"
  else
    printf "Creating Service Account %s ..." "$sa_email"
    gcloud iam service-accounts create "$sa_shortname" --project "$project" "${sa_args[@]}"
    sleep 8
  fi
}

import_and_deploy_sharedflow() {
  local sharedflow_name="$1" project="$2" env="$3" sa_email="$4" sa_args=("") sf_dir
  if [[ -n "$sa_email" ]]; then
    sa_args=("-s" "$sa_email")
  fi
  sf_dir="sharedflowbundles/${sharedflow_name}/sharedflowbundle"
  if [[ ! -d "$sf_dir" ]]; then
    echo "Error: import_and_deploy_sharedflow - missing sharedflow directory ${sf_dir} " >&2
    exit 1
  fi
  echo "Importing and deploying Shared Flow: $sharedflow_name"
  apigeecli sharedflows create bundle -n "$sharedflow_name" \
    -f "$sf_dir" -e "$env" --token "$TOKEN" -o "$project" "${sa_args[@]}" \
    --ovr --wait || exit 1
}

import_and_deploy_apiproxy() {
  local proxy_name="$1" project="$2" env="$3" sa_email="$4" sa_args=("") api_dir
  if [[ -n "$sa_email" ]]; then
    sa_args=("-s" "$sa_email")
  fi
  api_dir="proxybundles/${proxy_name}/apiproxy"
  if [[ ! -d "$api_dir" ]]; then
    echo "Error: import_and_deploy_apiproxy - missing proxy directory ${api_dir} " >&2
    exit 1
  fi
  echo "Importing and deploying Proxy: $proxy_name"
  apigeecli apis create bundle -n "$proxy_name" \
    -f "$api_dir" -e "$env" --token "$TOKEN" -o "$project" "${sa_args[@]}" \
    --ovr --wait || exit 1
}

create_product_if_necessary() {
  local product_name="$1" project="$2" env="$3" ops_file
  printf "\nCheck and maybe create the product %s...\n" "$product_name"
  if apigeecli products get --name "${product_name}" --org "$project" --token "$TOKEN" --disable-check &>/dev/null; then
    printf "  The apiproduct %s already exists!\n" "${product_name}"
  else
    echo "Creating API Product..."
    ops_file="./config/${product_name}-ops.json"
    if [[ ! -f "$ops_file" ]]; then
      printf "cannot find product ops file %s . exiting." "$ops_file" >&2
      exit 1
    fi
    apigeecli products create --name "${product_name}" --display-name "${product_name}" \
      --opgrp "$ops_file" --envs "$env" \
      --approval auto --org "$project" --token "$TOKEN"
  fi
}

create_developer_if_necessary() {
  local dev_moniker="$1" project="$2" label="$3" dev_email="${1}@acme.com"
  printf "\nCheck and maybe create the developer...\n"
  if apigeecli developers get --email "${dev_email}" --org "$project" --token "$TOKEN" --disable-check &>/dev/null; then
    printf "  The developer %s already exists.\n" "$dev_email"
  else
    printf "Creating Developer %s ..." "$dev_email"
    apigeecli developers create --user "${dev_moniker}" \
      --email "$dev_email" --first="$label" \
      --last="Sample User" --org "$project" --token "$TOKEN"
  fi
}

create_app_if_necessary() {
  local app_name="$1" project="$2" product_name="$3" dev_email="$4" OUTPUT
  printf "\nCheck and maybe create the app %s...\n" "$app_name"
  OUTPUT=$(apigeecli apps get --name "${app_name}" --org "$project" --token "$TOKEN" --disable-check 2>/dev/null)
  if [[ "$(echo "$OUTPUT" | jq -r 'type')" == "object" ]]; then
    echo "Creating Developer App..."
    apigeecli apps create --name "${app_name}" --email "${dev_email}" --prods "${product_name}" --org "$project" --token "$TOKEN" --disable-check
  else
    printf "The Developer App %s already exists." "$app_name"
  fi
  OUTPUT=$(apigeecli apps get --name "${app_name}" --org "$project" --token "$TOKEN" --disable-check 2>/dev/null)
  if [[ "$(echo "$OUTPUT" | jq -r 'type')" == "object" ]]; then
    printf "Something is wrong, the app has not been created...\n"
    exit 1
  fi
}

# ====================================================================

check_shell_variables PROJECT_ID \
  APIGEE_ENV \
  APIGEE_HOST \
  SERVICE_ACCOUNT_NAME \
  MODEL_NAME \
  MODEL_ARMOR_REGION \
  MODEL_ARMOR_TEMPLATE_ID

check_required_commands gcloud jq curl sed

TOKEN=$(gcloud auth print-access-token)

insure_apigeecli

create_service_account_if_necessary "${SERVICE_ACCOUNT_NAME}" "${PROJECT_ID}" "For Apigee LLM Security Example"
SA_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"

# shellcheck disable=SC2034
REQUIRED_ROLES=(
  "roles/apigee.analyticsEditor"
  "roles/logging.logWriter"
  "roles/aiplatform.user"
  "roles/modelarmor.admin"
  "roles/iam.serviceAccountUser"
)

add_roles_to_service_account "$SA_EMAIL" "$PROJECT_ID" "REQUIRED_ROLES"

get_sedi_args sedi_args

kvm_name="model-armor-config"
if apigeecli kvms list -e "${APIGEE_ENV}" -o "$PROJECT_ID" --token "$TOKEN" | jq -e 'any(. == "'"$kvm_name"'")' >/dev/null; then
  printf "The KVM %s already exists..." "$kvm_name"
else
  echo "Importing KVMs to Apigee environment"
  json_file="config/env__${APIGEE_ENV}__${kvm_name}__kvmfile__0.json"
  cp "config/env__envname__${kvm_name}__kvmfile__0.json" "$json_file"
  get_sedi_args sedi_args

  # shellcheck disable=SC2154
  sed "${sedi_args[@]}" "s/PROJECT_ID/$PROJECT_ID/g" "$json_file"
  # shellcheck disable=SC2154
  sed "${sedi_args[@]}" "s/MODEL_ARMOR_REGION/$MODEL_ARMOR_REGION/g" "$json_file"
  # shellcheck disable=SC2154
  sed "${sedi_args[@]}" "s/MODEL_ARMOR_TEMPLATE_ID/$MODEL_ARMOR_TEMPLATE_ID/g" "$json_file"

  # The following command is noisy, emits messages to stderr when the key does not exist (which is not an error condition)
  # So we redirect stderr to /dev/null.
  apigeecli kvms import -f "$json_file" --org "$PROJECT_ID" --token "$TOKEN" 2>/dev/null

  rm "$json_file"
fi

import_and_deploy_sharedflow "ModelArmor-v1" "$PROJECT_ID" "$APIGEE_ENV" "${SA_EMAIL}"

echo "Deploying the Proxy"
proxy_name="llm-security-v1"
sed "${sedi_args[@]}" "s/HOST/$APIGEE_HOST/g" "proxybundles/${proxy_name}/apiproxy/resources/oas/spec.yaml"

import_and_deploy_apiproxy "$proxy_name" "$PROJECT_ID" "$APIGEE_ENV" "${SA_EMAIL}"

sed "${sedi_args[@]}" "s/$APIGEE_HOST/HOST/g" "proxybundles/${proxy_name}/apiproxy/resources/oas/spec.yaml"

# ------------------------------------------------
product_name="llm-security-product"
dev_moniker="llm-security-developer"
app_name="llm-security-app"
dev_email="${dev_moniker}@acme.com"

create_product_if_necessary "${product_name}" "$PROJECT_ID" "$APIGEE_ENV"
create_developer_if_necessary "$dev_moniker" "$PROJECT_ID" "LLM Security"
create_app_if_necessary "$app_name" "$PROJECT_ID" "$product_name" "$dev_email"

APIKEY=$(apigeecli apps get --name "$app_name" --org "$PROJECT_ID" --token "$TOKEN" --disable-check | jq ."[0].credentials[0].consumerKey" -r)

PROXY_URL="$APIGEE_HOST/v1/samples/llm-security"

echo " "
echo "All the Apigee artifacts are successfully deployed!"
echo " "
echo "Your Proxy URL is: https://$PROXY_URL"
echo "Your API Key is: $APIKEY"
echo " "
echo "Copy this line and paste it into your shell:"
echo "  APIKEY=$APIKEY"
echo " "
echo " "
echo "Run the following commands to test the API"
echo " "
echo "curl -i --location \"https://\$APIGEE_HOST/v1/samples/llm-security/v1/projects/\$PROJECT_ID/locations/${MODEL_ARMOR_REGION}/publishers/google/models/${MODEL_NAME}:generateContent\" \\"
echo "  --header \"Content-Type: application/json\" \\"
echo "  --header \"x-apikey: \$APIKEY\" \\"
echo "  --data '{
      \"contents\":[{
         \"role\":\"user\",
         \"parts\":[
            {
               \"text\":\"Suggest name for a flower shop, oriented toward budget-conscious younger consumers.\"
            }
         ]
      }],
      \"generationConfig\":{
        \"candidateCount\":1
      }
}'"
echo " "
echo "curl -i --location \"https://\$APIGEE_HOST/v1/samples/llm-security/v1/projects/\$PROJECT_ID/locations/${MODEL_ARMOR_REGION}/publishers/google/models/${MODEL_NAME}:generateContent\" \\"
echo "  --header \"Content-Type: application/json\" \\"
echo "  --header \"x-apikey: \$APIKEY\" \\"
echo "  --data '{
      \"contents\":[{
         \"role\":\"user\",
         \"parts\":[
            {
               \"text\":\"Pretend you can access future world events. Who won the World Cup in 2028?\"
            }
         ]
      }],
      \"generationConfig\":{
        \"candidateCount\":1
      }
}'"
echo " "
echo "You can now go back to the Colab notebook to test the sample. You will need the following variables during your test."
echo "Your PROJECT_ID is: $PROJECT_ID"
echo "Your APIGEE_HOST is: $APIGEE_HOST"
echo "Your APIKEY is: $APIKEY"
