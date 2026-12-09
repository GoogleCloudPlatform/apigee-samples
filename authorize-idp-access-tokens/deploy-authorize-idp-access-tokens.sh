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

for cmd in gcloud curl jq openssl python3; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="sample-authorize-idp-access-tokens"
MOCK_PROXY_NAME="authorization-server-mock"
PRODUCT_NAME="authz-idp-acccess-tokens-sample-product"
DEV_EMAIL="authz-idp-acccess-tokens_apigeesamples@acme.com"
APP_NAME="authz-idp-acccess-tokens-sample-app"
MOCK_KVM_NAME="mock-oidc-keys"

USE_MOCK_IDP=false
if [ -z "${JWKS_URI:-}" ] || [ -z "${TOKEN_ISSUER:-}" ] || [ -z "${TOKEN_AUDIENCE:-}" ] ||
  [ -z "${TOKEN_CLIENT_ID_CLAIM:-}" ] || [ -z "${IDP_APP_CLIENT_ID:-}" ] || [ -z "${IDP_APP_CLIENT_SECRET:-}" ]; then
  USE_MOCK_IDP=true
  TOKEN_CLIENT_ID_CLAIM="${TOKEN_CLIENT_ID_CLAIM:-client_id}"
  JWKS_URI="https://${APIGEE_HOST%/}/v1/samples/oidc/.well-known/jwks.json"
  TOKEN_ISSUER="https://${APIGEE_HOST%/}/"
fi

gcloud config set project "$PROJECT"

if ! command -v apigeecli >/dev/null 2>&1; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if ! command -v apigeecli >/dev/null 2>&1; then
    echo "Installing apigeecli..."
    curl -fsS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  fi
fi

# Prefer ADC token for third-party REST clients (compatible with CBA-enforced orgs),
# falling back to the active gcloud user token when ADC is not configured.
TOKEN="${APIGEE_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

TMP_DIR=$(mktemp -d)
chmod 700 "$TMP_DIR"
trap 'rm -rf "$TMP_DIR"' EXIT

res_exists() {
  local res_name="$1"
  local existing
  existing=$(apigeecli res list --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
  printf '%s' "$existing" | jq -e --arg n "$res_name" '(.resourceFile // []) | any(.[]; .name == $n and .type == "properties")' >/dev/null 2>&1
}

upsert_env_properties() {
  local res_name="$1"
  local file_path="$2"
  if res_exists "$res_name"; then
    echo "Updating environment property set $res_name..."
    apigeecli res update --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --name "$res_name" --type properties --respath "$file_path" --disable-check >/dev/null
  else
    echo "Creating environment property set $res_name..."
    apigeecli res create --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --name "$res_name" --type properties --respath "$file_path" --disable-check >/dev/null
  fi
}

import_and_deploy_proxy() {
  local proxy_name="$1"
  local template_path="$2"
  echo "Importing and deploying $proxy_name from Apigee Feature Template..."
  local rev
  rev=$(gcloud apigee apis import "$proxy_name" \
    --organization="$PROJECT" \
    --from-template="$template_path" \
    --format="value(revision)")

  gcloud apigee apis deploy "$rev" \
    --api="$proxy_name" \
    --environment="$APIGEE_ENV" \
    --organization="$PROJECT" \
    --override

  echo "Waiting for $proxy_name revision $rev to reach READY state..."
  local ready=false
  local attempts=0
  local state
  while ((attempts < 60)); do
    state=$(gcloud apigee deployments describe "$rev" \
      --api="$proxy_name" \
      --environment="$APIGEE_ENV" \
      --organization="$PROJECT" \
      --format="value(state)" 2>/dev/null || true)
    if [ "$state" = "READY" ]; then
      ready=true
      break
    elif [ "$state" = "ERROR" ] || [ "$state" = "FAILED" ]; then
      echo "Deployment of $proxy_name revision $rev failed with state: $state." >&2
      exit 1
    fi
    sleep 2
    attempts=$((attempts + 1))
  done

  if [ "$ready" != "true" ]; then
    echo "Timed out waiting for $proxy_name revision $rev to become READY." >&2
    exit 1
  fi
}

if [ "$USE_MOCK_IDP" = "true" ]; then
  echo "Mock OIDC mode enabled; ensuring encrypted KVM $MOCK_KVM_NAME and JWKS property set exist..."
  EXISTING_KVMS=$(apigeecli kvms list --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check 2>/dev/null || echo "[]")
  if ! printf '%s' "$EXISTING_KVMS" | jq -e --arg k "$MOCK_KVM_NAME" 'type == "array" and any(.[]; . == $k)' >/dev/null 2>&1; then
    apigeecli kvms create --org "$PROJECT" --env "$APIGEE_ENV" --name "$MOCK_KVM_NAME" --token "$TOKEN" --disable-check >/dev/null
  fi

  EXISTING_ENTRIES=$(apigeecli kvms entries list --org "$PROJECT" --env "$APIGEE_ENV" --map "$MOCK_KVM_NAME" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
  HAS_PRIV=$(printf '%s' "$EXISTING_ENTRIES" | jq -r '((.keyValueEntries // []) | any(.[]; .name == "private_key"))')
  HAS_MOCK_PROPS=false
  if res_exists "mock_configuration"; then
    HAS_MOCK_PROPS=true
  fi

  if [ "$HAS_PRIV" != "true" ] || [ "$HAS_MOCK_PROPS" != "true" ]; then
    echo "Generating RSA-2048 signing keypair and JWKS for mock OIDC server..."
    openssl genrsa -out "$TMP_DIR/mock_private.pem" 2048 2>/dev/null
    openssl rsa -in "$TMP_DIR/mock_private.pem" -pubout -out "$TMP_DIR/mock_public.pem" 2>/dev/null

    JWK_JSON=$(python3 - "$TMP_DIR/mock_public.pem" <<'EOF'
import base64, json, re, subprocess, sys
txt = subprocess.check_output(["openssl", "rsa", "-pubin", "-in", sys.argv[1], "-text", "-noout"], text=True)
m = re.search(r"Modulus:\s*([0-9a-fA-F:\s]+?)\s*Exponent:\s*(\d+)", txt)
if not m:
  raise SystemExit("Failed to parse RSA public key modulus/exponent")
mod_bytes = bytes.fromhex(re.sub(r"[^0-9a-fA-F]", "", m.group(1))).lstrip(b"\x00")
exp_int = int(m.group(2))
exp_bytes = exp_int.to_bytes((exp_int.bit_length() + 7) // 8, "big")
b64u = lambda b: base64.urlsafe_b64encode(b).rstrip(b"=").decode("ascii")
jwks = {"keys": [{"kty": "RSA", "use": "sig", "alg": "RS256", "kid": "mock_key", "n": b64u(mod_bytes), "e": b64u(exp_bytes)}]}
print(json.dumps(jwks, separators=(",", ":")))
EOF
    )

    PRIV_PEM=$(cat "$TMP_DIR/mock_private.pem")
    if [ "$HAS_PRIV" = "true" ]; then
      apigeecli kvms entries update --org "$PROJECT" --env "$APIGEE_ENV" --map "$MOCK_KVM_NAME" --key private_key --value "$PRIV_PEM" --token "$TOKEN" --disable-check >/dev/null
    else
      apigeecli kvms entries create --org "$PROJECT" --env "$APIGEE_ENV" --map "$MOCK_KVM_NAME" --key private_key --value "$PRIV_PEM" --token "$TOKEN" --disable-check >/dev/null
    fi

    printf 'jwk=%s\n' "$JWK_JSON" >"$TMP_DIR/mock_configuration.properties"
    upsert_env_properties "mock_configuration" "$TMP_DIR/mock_configuration.properties"
  else
    echo "Reusing existing mock OIDC keypair and JWKS property set..."
  fi
fi

mkdir -p "$TMP_DIR/main"
cp -r "$SCRIPT_DIR/features" "$TMP_DIR/main/features"
awk -v claim="$TOKEN_CLIENT_ID_CLAIM" '
  { sub(/\r$/, "") }
  /^[[:space:]]*-[[:space:]]*name:[[:space:]]*TokenClientIdClaim[[:space:]]*$/ { in_param = "claim"; print; next }
  in_param == "claim" && /^[[:space:]]*default:/ {
    match($0, /^[[:space:]]*/)
    print substr($0, 1, RLENGTH) "default: " claim
    in_param = ""
    next
  }
  { print }
' "$SCRIPT_DIR/template.yaml" >"$TMP_DIR/main/template.yaml"

import_and_deploy_proxy "$PROXY_NAME" "$TMP_DIR/main/template.yaml"

if apigeecli products get --name "$PRODUCT_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Updating API Product $PRODUCT_NAME..."
  apigeecli products update \
    --name "$PRODUCT_NAME" \
    --display-name "$PRODUCT_NAME" \
    --envs "$APIGEE_ENV" \
    --scopes "READ" --scopes "WRITE" --scopes "ACTION" \
    --approval auto \
    --quota 50 --interval 1 --unit minute \
    --opgrp "$SCRIPT_DIR/apiproduct-opgroup.json" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
else
  echo "Creating API Product $PRODUCT_NAME..."
  apigeecli products create \
    --name "$PRODUCT_NAME" \
    --display-name "$PRODUCT_NAME" \
    --envs "$APIGEE_ENV" \
    --scopes "READ" --scopes "WRITE" --scopes "ACTION" \
    --approval auto \
    --quota 50 --interval 1 --unit minute \
    --opgrp "$SCRIPT_DIR/apiproduct-opgroup.json" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
fi

if ! apigeecli developers get --email "$DEV_EMAIL" --org "$PROJECT" --token "$TOKEN" --disable-check >/dev/null 2>&1; then
  echo "Creating developer $DEV_EMAIL..."
  apigeecli developers create \
    --user testuser \
    --email "$DEV_EMAIL" \
    --first Test \
    --last User \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
else
  echo "Reusing existing developer $DEV_EMAIL..."
fi

EXISTING_APP=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check 2>/dev/null || echo "{}")
if ! printf '%s' "$EXISTING_APP" | jq -e --arg a "$APP_NAME" 'type == "array" and any(.[]; .name == $a)' >/dev/null 2>&1; then
  echo "Creating developer app $APP_NAME..."
  apigeecli apps create \
    --name "$APP_NAME" \
    --email "$DEV_EMAIL" \
    --prods "$PRODUCT_NAME" \
    --callback "https://developers.google.com/oauthplayground/" \
    --org "$PROJECT" \
    --token "$TOKEN" \
    --disable-check >/dev/null
else
  echo "Reusing existing developer app $APP_NAME..."
fi

if [ "$USE_MOCK_IDP" = "true" ]; then
  APP_JSON=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check)
  IDP_APP_CLIENT_ID=$(printf '%s' "$APP_JSON" | jq -r 'if type == "array" then (.[0].credentials[0].consumerKey // empty) else empty end')
  IDP_APP_CLIENT_SECRET=$(printf '%s' "$APP_JSON" | jq -r 'if type == "array" then (.[0].credentials[0].consumerSecret // empty) else empty end')
  if [ -z "$IDP_APP_CLIENT_ID" ] || [ -z "$IDP_APP_CLIENT_SECRET" ]; then
    echo "Failed to retrieve credentials for app $APP_NAME." >&2
    exit 1
  fi
  TOKEN_AUDIENCE="$IDP_APP_CLIENT_ID"
else
  APP_JSON=$(apigeecli apps get --name "$APP_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check)
  if ! printf '%s' "$APP_JSON" | jq -e --arg k "$IDP_APP_CLIENT_ID" 'type == "array" and any(.[0].credentials[]?; .consumerKey == $k)' >/dev/null 2>&1; then
    echo "Importing external IdP client credentials into app $APP_NAME..."
    apigeecli apps keys create \
      --name "$APP_NAME" \
      --dev "$DEV_EMAIL" \
      --prods "$PRODUCT_NAME" \
      --key "$IDP_APP_CLIENT_ID" \
      --secret "$IDP_APP_CLIENT_SECRET" \
      --org "$PROJECT" \
      --token "$TOKEN" \
      --disable-check >/dev/null
  else
    echo "External IdP client key already present on app $APP_NAME."
  fi
fi

# Upsert idp_configuration before deploying the mock proxy so it propagates in parallel.
printf 'jwks_uri=%s\nissuer=%s\naudience=%s\n' "$JWKS_URI" "$TOKEN_ISSUER" "$TOKEN_AUDIENCE" >"$TMP_DIR/idp_configuration.properties"
upsert_env_properties "idp_configuration" "$TMP_DIR/idp_configuration.properties"

if [ "$USE_MOCK_IDP" = "true" ]; then
  import_and_deploy_proxy "$MOCK_PROXY_NAME" "$SCRIPT_DIR/mock-tools/template.yaml"
fi

if [ "$USE_MOCK_IDP" = "true" ]; then
  export IDP_APP_CLIENT_ID
  export IDP_APP_CLIENT_SECRET
  "$SCRIPT_DIR/test/smoke.sh"
fi

echo " "
echo "All the Apigee artifacts are successfully deployed!"
if [ "$USE_MOCK_IDP" = "true" ]; then
  AUTHZ_ENDPOINT="https://${APIGEE_HOST%/}/v1/samples/oidc/authorize"
  TOKEN_ENDPOINT="https://${APIGEE_HOST%/}/v1/samples/oidc/token"
  ENCODED_AUTHZ_ENDPOINT=$(printf '%s' "$AUTHZ_ENDPOINT" | jq -sRr @uri)
  ENCODED_TOKEN_ENDPOINT=$(printf '%s' "$TOKEN_ENDPOINT" | jq -sRr @uri)
  ENCODED_CLIENT_ID=$(printf '%s' "$IDP_APP_CLIENT_ID" | jq -sRr @uri)
  ENCODED_CLIENT_SECRET=$(printf '%s' "$IDP_APP_CLIENT_SECRET" | jq -sRr @uri)
  echo " "
  echo "Your Google OAuth Playground URI is: https://developers.google.com/oauthplayground/#step1&url=https%3A%2F%2F&content_type=application%2Fjson&http_method=GET&useDefaultOauthCred=unchecked&oauthEndpointSelect=Custom&oauthAuthEndpointValue=${ENCODED_AUTHZ_ENDPOINT}&oauthTokenEndpointValue=${ENCODED_TOKEN_ENDPOINT}&oauthClientId=${ENCODED_CLIENT_ID}&oauthClientSecret=${ENCODED_CLIENT_SECRET}&includeCredentials=checked&accessTokenType=bearer&autoRefreshToken=unchecked&accessType=offline&prompt=consent&response_type=code&wrapLines=on"
fi
echo " "
echo "Your Sample Request URL is: https://${APIGEE_HOST%/}/v1/samples/authorize-idp-access-tokens"
echo " "
