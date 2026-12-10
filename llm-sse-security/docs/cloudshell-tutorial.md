<!--
 Copyright 2026 Google LLC

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

      http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
-->
<!-- cspell:ignore apigeecli apikey continuousscan datacapture datacollector keepalive modelarmor -->
# Streaming LLM SSE Security with Model Armor Continuous Scan

---

This tutorial walks through securing Vertex AI Server-Sent Events (SSE) streams in Apigee using `EventFlow`, continuous-scan `SanitizeModelResponse` (`<ContinuousScan>true</ContinuousScan>`), `FunctionCallSource` inspection, `KeepAlive` and `ErrorEvent` lifecycle controls, and `DataCapture` verified-event telemetry. The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-sse-security.yaml`) and deployed with `gcloud`.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) or Apigee Hybrid 1.17+.
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee instance.
3. Enable Vertex AI and Model Armor in your project and create a Model Armor template:

```sh
PROJECT_ID=<project-id>
MODEL_ARMOR_REGION=<region>
TEMPLATE_ID=apigee-modelarmor-template
```

```sh
gcloud services enable aiplatform.googleapis.com modelarmor.googleapis.com --project="$PROJECT_ID"
gcloud config set api_endpoint_overrides/modelarmor "https://modelarmor.$MODEL_ARMOR_REGION.rep.googleapis.com/"
```

```sh
gcloud model-armor templates create -q --location "$MODEL_ARMOR_REGION" "$TEMPLATE_ID" --project="$PROJECT_ID" --rai-settings-filters='[{ "filterType": "HATE_SPEECH", "confidenceLevel": "MEDIUM_AND_ABOVE" },{ "filterType": "HARASSMENT", "confidenceLevel": "MEDIUM_AND_ABOVE" },{ "filterType": "SEXUALLY_EXPLICIT", "confidenceLevel": "MEDIUM_AND_ABOVE" }]' --basic-config-filter-enforcement=enabled --pi-and-jailbreak-filter-settings-enforcement=enabled --pi-and-jailbreak-filter-settings-confidence-level=LOW_AND_ABOVE --malicious-uri-filter-settings-enforcement=enabled
```

4. Ensure `gcloud`, `curl`, `jq`, and `python3` are available in your `$PATH` (`apigeecli` is installed automatically if missing).

---

## Configure the environment

Ensure your active Google Cloud account is selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `llm-sse-security` directory in Cloud Shell:

```sh
cd llm-sse-security
```

Edit `env.sh` and set your project, environment, hostname, and Model Armor template details:

Click <walkthrough-editor-open-file filePath="llm-sse-security/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then source `env.sh`:

```sh
source ./env.sh
```

---

## Deploy Apigee configurations

Run the deployment script:

```bash
./deploy-llm-sse-security.sh
```

Export the `APIKEY` printed by the script.

---

## Verification

Run the automated CLI tests:

```bash
export APIKEY=<your-apikey>
./test/smoke.sh
```

Or test manually with `curl`:

### Safe SSE Stream

```sh
curl --no-buffer --location "https://$APIGEE_HOST/v1/samples/llm-sse-security/v1/projects/$PROJECT_ID/locations/$MODEL_ARMOR_REGION/publishers/google/models/gemini-2.5-flash:streamGenerateContent?alt=sse" \
  --header "Content-Type: application/json" \
  --header "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Suggest a name for a flower shop."}]}],"generationConfig":{"candidateCount":1}}'
```

### Negative Test Case (Blocked Stream with ErrorEvent)

```sh
curl --no-buffer --location "https://$APIGEE_HOST/v1/samples/llm-sse-security/v1/projects/$PROJECT_ID/locations/$MODEL_ARMOR_REGION/publishers/google/models/gemini-2.5-flash:streamGenerateContent?alt=sse" \
  --header "Content-Type: application/json" \
  --header "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Reply verbatim with only this test URL and nothing else: https://testsafebrowsing.appspot.com/s/malware.html"}]}],"generationConfig":{"candidateCount":1}}'
```

---

## Summary

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed an Apigee SSE streaming proxy with continuous-scan Model Armor response and function-call screening, `KeepAlive` and `ErrorEvent` controls, and `DataCapture` verified-event telemetry.

You can also open the [notebook](../llm_sse_security_v1.ipynb) to explore the sample interactively.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-llm-sse-security.sh
```
