#!/bin/bash
set -euo pipefail

# Copyright 2025 Google LLC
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

for cmd in gcloud curl jq mvn; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_NAME="java-callout"

echo "This script downloads Apigee JAR files and installs them into the local Maven repo."

mkdir -p "$SCRIPT_DIR/callout/lib" "$SCRIPT_DIR/apiproxy/resources/java"

curl -fsSL "https://us-maven.pkg.dev/apigee-release/apigee-java-callout-dependencies/com/apigee/gateway/libraries/message-flow/1.0.0/message-flow-1.0.0.jar" \
  -o "$SCRIPT_DIR/callout/lib/message-flow-1.0.0.jar"

mvn install:install-file \
  -Dfile="$SCRIPT_DIR/callout/lib/message-flow-1.0.0.jar" \
  -DgroupId=com.apigee.gateway.libraries \
  -DartifactId=message-flow \
  -Dversion=1.0.0 \
  -Dpackaging=jar \
  -DgeneratePom=true

curl -fsSL "https://us-maven.pkg.dev/apigee-release/apigee-java-callout-dependencies/com/apigee/infra/libraries/expressions/1.0.0/expressions-1.0.0.jar" \
  -o "$SCRIPT_DIR/callout/lib/expressions-1.0.0.jar"

mvn install:install-file \
  -Dfile="$SCRIPT_DIR/callout/lib/expressions-1.0.0.jar" \
  -DgroupId=com.apigee.infra.libraries \
  -DartifactId=expressions \
  -Dversion=1.0.0 \
  -Dpackaging=jar \
  -DgeneratePom=true

echo "Apigee JAR files have been installed into the local Maven repo."

echo "Compiling the custom jar file."
(cd "$SCRIPT_DIR/callout" && mvn clean package)
echo "Custom jar file compilation complete."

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

echo "Deploying Apigee artifacts..."

echo "Importing and Deploying Apigee $PROXY_NAME proxy..."
REV=$(apigeecli apis create bundle -f "$SCRIPT_DIR/apiproxy" -n "$PROXY_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check | jq -r 'try (.revision // empty) catch empty')
if [ -z "$REV" ]; then
  echo "Error: Failed to import proxy bundle or retrieve revision." >&2
  exit 1
fi

apigeecli apis deploy --wait --name "$PROXY_NAME" --ovr --rev "$REV" --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN"

export PROXY_URL="${APIGEE_HOST%/}/v1/samples/$PROXY_NAME"

"$SCRIPT_DIR/test/smoke.sh"

echo " "
echo "All of the Apigee artifacts have been successfully deployed!"
echo " "
echo "Your Proxy URL is: https://$PROXY_URL"
echo " "
echo "You can test your proxy using the following command:"
echo "curl -i https://$PROXY_URL/"
echo " "
