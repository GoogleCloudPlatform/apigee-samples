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

check_shell_variables PROJECT
check_required_commands gcloud jq curl

# shellcheck disable=SC2034
TOKEN="${TOKEN:-$(gcloud auth print-access-token)}"
insure_apigeecli

delete_apiproxy cel-evaluator-demo "$PROJECT"

echo "Removing local build artifacts..."
rm -rf "${scriptdir}/apiproxy/resources/java" \
  "${scriptdir}/callout/lib" \
  "${scriptdir}/callout/target"
rmdir "${scriptdir}/apiproxy/resources" 2>/dev/null || true

echo "Cleanup complete."
