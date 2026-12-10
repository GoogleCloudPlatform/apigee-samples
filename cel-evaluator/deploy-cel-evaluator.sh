#!/bin/bash

# Copyright 2025-2026 Google LLC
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

set -euo pipefail

for var in PROJECT APIGEE_ENV APIGEE_HOST; do
  if [ -z "${!var:-}" ]; then
    echo "No $var variable set" >&2
    exit 1
  fi
done

for cmd in gcloud mvn java curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 1
  fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
PROXY_NAME="cel-evaluator-demo"

cd "$SCRIPT_DIR"

echo "Downloading Apigee Java callout dependencies..."
mkdir -p callout/lib apiproxy/resources/java

url_mf="https://us-maven.pkg.dev/apigee-release/apigee-java-callout-dependencies/com/apigee/gateway/libraries/message-flow/1.0.0/message-flow-1.0.0.jar"
if [ ! -f "callout/lib/message-flow-1.0.0.jar" ]; then
  echo "Downloading message-flow-1.0.0.jar..."
  curl -fsSL "$url_mf" -o callout/lib/message-flow-1.0.0.jar
fi

mvn -q install:install-file \
  -Dfile=callout/lib/message-flow-1.0.0.jar \
  -DgroupId=com.apigee.gateway.libraries \
  -DartifactId=message-flow \
  -Dversion=1.0.0 \
  -Dpackaging=jar \
  -DgeneratePom=true

url_exp="https://us-maven.pkg.dev/apigee-release/apigee-java-callout-dependencies/com/apigee/infra/libraries/expressions/1.0.0/expressions-1.0.0.jar"
if [ ! -f "callout/lib/expressions-1.0.0.jar" ]; then
  echo "Downloading expressions-1.0.0.jar..."
  curl -fsSL "$url_exp" -o callout/lib/expressions-1.0.0.jar
fi

mvn -q install:install-file \
  -Dfile=callout/lib/expressions-1.0.0.jar \
  -DgroupId=com.apigee.infra.libraries \
  -DartifactId=expressions \
  -Dversion=1.0.0 \
  -Dpackaging=jar \
  -DgeneratePom=true

echo "Building the CEL Evaluator Java callout..."
(cd callout && mvn clean package)

if ! command -v apigeecli >/dev/null 2>&1; then
  export PATH="$PATH:$HOME/.apigeecli/bin"
  if ! command -v apigeecli >/dev/null 2>&1; then
    echo "Installing apigeecli..."
    curl -fsS https://raw.githubusercontent.com/apigee/apigeecli/main/downloadLatest.sh | bash
  fi
fi

# Prefer ADC token for third-party REST clients (compatible with CBA-enforced orgs),
# falling back to the active gcloud user token when ADC is not configured.
TOKEN="${APIGEE_TOKEN:-${TOKEN:-}}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi

echo "Importing and deploying $PROXY_NAME proxy..."
REV=$(apigeecli apis create bundle -f apiproxy -n "$PROXY_NAME" --org "$PROJECT" --token "$TOKEN" --disable-check | jq -r '.revision')
apigeecli apis deploy --wait --name "$PROXY_NAME" --ovr --rev "$REV" --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check

export PROXY_URL="${APIGEE_HOST%/}/v1/samples/cel-evaluator-example"

echo "Running smoke tests..."
./test/smoke.sh

echo " "
echo "All Apigee artifacts have been deployed and verified."
echo " "
echo "Proxy URL: https://$PROXY_URL"
echo "Apigee Debug: https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT}"
echo "Apigee Develop: https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/develop/${REV}?project=${PROJECT}"
echo " "
echo "Sample request:"
echo "  curl -s \"https://$PROXY_URL?name=Apigee\" | jq ."
echo " "
