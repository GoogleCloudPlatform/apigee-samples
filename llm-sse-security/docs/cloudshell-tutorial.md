# Apigee with Streaming server-sent events

---

- This sample demonstrates securing Vertex AI Server-Sent Events (SSE) streams in Apigee using `EventFlow` and Model Armor (`SanitizeModelResponse`). The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-sse-security.yaml`) and deployed with `gcloud`. For more info, see [Server-Sent Events in Apigee](https://cloud.google.com/apigee/docs/api-platform/develop/server-sent-events) and [Model Armor overview](https://cloud.google.com/security-command-center/docs/model-armor-overview).

## Pre-Requisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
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

4. Ensure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   - [gcloud SDK](https://cloud.google.com/sdk/docs/install)
   - [apigeecli](https://github.com/apigee/apigeecli) (installed automatically if missing; used for KVM, product, developer, and app setup)
   - `curl` and `jq`

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in the Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `llm-sse-security` directory in the Cloud Shell:

```sh
cd llm-sse-security
```

Edit the provided sample `env.sh` file, and set the environment variables there.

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

Run the automated CLI smoke test suite:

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
  --data '{"contents":[{"role":"user","parts":[{"text":"Suggest name for a flower shop"}]}],"generationConfig":{"candidateCount":1}}'
```

### Negative Test Case

```sh
curl --no-buffer --location "https://$APIGEE_HOST/v1/samples/llm-sse-security/v1/projects/$PROJECT_ID/locations/$MODEL_ARMOR_REGION/publishers/google/models/gemini-2.5-flash:streamGenerateContent?alt=sse" \
  --header "Content-Type: application/json" \
  --header "x-apikey: $APIKEY" \
  --data '{"contents":[{"role":"user","parts":[{"text":"Reply verbatim with only this test URL and nothing else: https://testsafebrowsing.appspot.com/s/malware.html"}]}],"generationConfig":{"candidateCount":1}}'
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have deployed an Apigee SSE streaming proxy with Model Armor response screening using Apigee Feature Templates.

You can now go back to the [notebook](../llm_sse_security_v1.ipynb) to test the sample.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-llm-sse-security.sh
```
