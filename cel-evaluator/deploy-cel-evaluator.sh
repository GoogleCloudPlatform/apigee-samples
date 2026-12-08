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

set -eo pipefail

scriptdir="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
source "${scriptdir}/../shlib/utils.sh"

check_shell_variables PROJECT APIGEE_ENV APIGEE_HOST
check_required_commands gcloud mvn java curl jq

cd "$scriptdir"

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

TOKEN="${TOKEN:-$(gcloud auth print-access-token)}"
insure_apigeecli

echo "Importing and deploying cel-evaluator-demo proxy..."
REV=$(apigeecli apis create bundle -f apiproxy -n cel-evaluator-demo --org "$PROJECT" --token "$TOKEN" --disable-check | jq -r '.revision')
apigeecli apis deploy --wait --name cel-evaluator-demo --ovr --rev "$REV" --org "$PROJECT" --env "$APIGEE_ENV" --token "$TOKEN" --disable-check

export PROXY_URL="$APIGEE_HOST/v1/samples/cel-evaluator-example"

echo "Running smoke tests..."
./test/smoke.sh

echo " "
echo "All Apigee artifacts have been deployed and verified."
echo " "
echo "Proxy URL: https://$PROXY_URL"
echo " "
echo "Sample request:"
echo "  curl -s \"https://$PROXY_URL?name=Apigee\" | jq ."
echo " "
