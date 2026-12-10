#!/bin/bash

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

export PROJECT="<GCP_PROJECT_ID>"
export APIGEE_HOST="<APIGEE_DOMAIN_NAME>"
export APIGEE_ENV="<APIGEE_ENVIRONMENT_NAME>"
# Optional overrides (defaults: 0.05 env baseline, 0.5 per-proxy override)
export ENV_TRACE_SAMPLING_RATE="${ENV_TRACE_SAMPLING_RATE:-0.05}"
export PROXY_TRACE_SAMPLING_RATE="${PROXY_TRACE_SAMPLING_RATE:-0.5}"

if [ "$PROJECT" != "<GCP_PROJECT_ID>" ]; then
  gcloud config set project "$PROJECT"
fi
