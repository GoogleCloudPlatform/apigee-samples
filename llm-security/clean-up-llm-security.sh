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

delete_app_if_necessary() {
  local app_name="$1" project="$2" dev_email="$3" dev_id OUTPUT
  printf "\nCheck and maybe delete the app %s...\n" "$app_name"
  OUTPUT=$(apigeecli apps get --name "${app_name}" --org "$project" --token "$TOKEN" --disable-check 2>/dev/null)
  if [[ "$(echo "$OUTPUT" | jq -r 'type')" == "object" ]]; then
    printf "  The Developer App %s does not exist.\n" "$app_name"
  else
    echo "  Deleting Developer App..."
    dev_id=$(apigeecli developers get --email "$dev_email" --org "$project" --token "$TOKEN" --disable-check | jq .'developerId' -r)
    apigeecli apps delete --id "$dev_id" --name "$app_name" --org "$project" --token "$TOKEN"
  fi
}

delete_developer_if_necessary() {
  local dev_email="$1" project="$2"
  printf "\nCheck and maybe delete the developer %s...\n" "$dev_email"
  if apigeecli developers get --email "${dev_email}" --org "$project" --token "$TOKEN" --disable-check &>/dev/null; then
    echo "  Deleting Developer..."
    apigeecli developers delete --email "$dev_email" --org "$project" --token "$TOKEN"
  else
    printf "  The developer %s does not exist.\n" "$dev_email"
  fi
}

delete_product_if_necessary() {
  local product_name="$1" project="$2"
  printf "\nCheck and maybe delete the product %s...\n" "$product_name"
  if apigeecli products get --name "${product_name}" --org "$project" --token "$TOKEN" --disable-check &>/dev/null; then
    echo "   Deleting API Product..."
    apigeecli products delete --name "$product_name" --org "$project" --token "$TOKEN"
  else
    printf "  The apiproduct %s does not exist\n" "${product_name}"
  fi
}

delete_kvm_if_necessary() {
  local kvm_name="$1" project="$2" env="$3"
  printf "\nCheck and maybe delete the KVM %s...\n" "$kvm_name"
  if apigeecli kvms list -e "${env}" -o "$project" --token "$TOKEN" | jq -e 'any(. == "'"$kvm_name"'")' >/dev/null; then
    echo "  Deleting KVM..."
    apigeecli kvms delete -n "$kvm_name" --env "$env" --org "$project" --token "$TOKEN"
  else
    echo "  The KVM $kvm_name does not exist..."
  fi
}

delete_deployable_asset() {
  local asset_type="$1" asset_name="$2" project="$3" collection="${1}s" envname rev outfile num_deploys
  printf "\nChecking %s %s\n" "$asset_type" "${asset_name}"
  if apigeecli "$collection" get --name "$asset_name" --org "$project" --token "$TOKEN" --disable-check &>/dev/null; then
    outfile=$(mktemp /tmp/apigee-samples.apigeecli.out.XXXXXX)
    if apigeecli "$collection" listdeploy --name "$asset_name" --org "$project" --token "$TOKEN" --disable-check >"$outfile" 2>&1; then
      num_deploys=$(jq -r '.deployments | length' "$outfile")
      if [[ $num_deploys -ne 0 ]]; then
        echo "Undeploying ${asset_name}"
        for ((i = 0; i < num_deploys; i++)); do
          envname=$(jq -r ".deployments[$i].environment" "$outfile")
          rev=$(jq -r ".deployments[$i].revision" "$outfile")
          apigeecli "$collection" undeploy --name "${asset_name}" --env "$envname" --rev "$rev" --org "$project" --token "$TOKEN" --disable-check
        done
      else
        printf "  There are no deployments of %s to remove.\n" "${asset_name}"
      fi
    fi
    [[ -f "$outfile" ]] && rm "$outfile"
    echo "Deleting ${asset_type} ${asset_name}"
    apigeecli "$collection" delete --name "${asset_name}" --org "$project" --token "$TOKEN" --disable-check
  else
    printf "  The %s %s does not exist.\n" "${asset_type}" "${asset_name}"
  fi
}

remove_roles_from_service_account() {
  # shellcheck disable=SC2034
  local sa_email="$1" project="$2" roles_var="$3" current_roles role
  declare -n assnd_roles="$roles_var"
  printf "\nChecking roles on service account %s ...\n" "$sa_email"
  if gcloud iam service-accounts describe "${sa_email}" --project="$project" --quiet &>/dev/null; then
    get_sa_roles "$sa_email" "$project" "current_roles"
    for role in "${assnd_roles[@]}"; do
      printf "\nChecking for '%s' role....\n" "${role}"
      if is_role_present "${role}" "current_roles"; then
        printf "Removing role '%s' for SA '%s'....\n" "${role}" "${sa_email}"
        gcloud projects remove-iam-policy-binding "$project" \
          --member="serviceAccount:${sa_email}" \
          --role="$role" &>/dev/null
      fi
    done
  else
    printf "  That service account does not exist.\n"
  fi
}

delete_sa_if_necessary() {
  local sa_email="$1" project="$2"
  printf "\nChecking Service Account %s...\n" "$sa_email"
  if gcloud iam service-accounts describe "${sa_email}" --project="$project" --quiet &>/dev/null; then
    printf "  Deleting the service account...\n"
    gcloud iam service-accounts delete "${sa_email}" --project "$project" --quiet
  else
    printf "  The service account %s does not exist.\n" "$sa_email"
  fi
}

# ====================================================================

check_shell_variables PROJECT_ID \
  APIGEE_ENV \
  SERVICE_ACCOUNT_NAME

check_required_commands gcloud jq curl

# shellcheck disable=SC2034
TOKEN=$(gcloud auth print-access-token)

insure_apigeecli

product_name="llm-security-product"
dev_moniker="llm-security-developer"
app_name="llm-security-app"
dev_email="${dev_moniker}@acme.com"
kvm_name="model-armor-config"

delete_app_if_necessary "$app_name" "$PROJECT_ID" "$dev_email"
delete_developer_if_necessary "$dev_email" "$PROJECT_ID"
delete_product_if_necessary "$product_name" "$PROJECT_ID"
delete_kvm_if_necessary "$kvm_name" "$PROJECT_ID" "$APIGEE_ENV"

delete_deployable_asset api "llm-security-v1" "$PROJECT_ID"
delete_deployable_asset sharedflow "ModelArmor-v1" "$PROJECT_ID"

# shellcheck disable=SC2034
ASSIGNED_ROLES=(
  "roles/apigee.analyticsEditor"
  "roles/logging.logWriter"
  "roles/aiplatform.user"
  "roles/modelarmor.admin"
  "roles/iam.serviceAccountUser"
)
SA_EMAIL="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
remove_roles_from_service_account "$SA_EMAIL" "$PROJECT_ID" "ASSIGNED_ROLES"

delete_sa_if_necessary "$SA_EMAIL" "$PROJECT_ID"

printf "\nAll done. All of the Apigee assets should have been removed.\n\n"
