# llm-routing

---

This sample demonstrates how Apigee routes OpenAI-compatible chat completion requests across Google Vertex AI, Mistral, and HuggingFace using Apigee Feature Templates (`template.yaml` and `features/llm-routing.yaml`).

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Enable Vertex AI (`aiplatform.googleapis.com`) and Cloud Logging (`logging.googleapis.com`) in your project
4. Optional (for external providers): create a [HuggingFace](https://huggingface.co/) Read Access Token and a [Mistral](https://console.mistral.ai/) API Key
5. Ensure `gcloud`, `curl`, `jq`, and `awk` are available on `$PATH` (Cloud Shell includes these; `deploy-llm-routing.sh` installs `apigeecli` if absent)

Steps in this walkthrough:

1. Ensure Vertex AI and Cloud Logging are enabled in your Google Cloud project.
2. Provision the service account, KVM, Apigee proxy (via `gcloud`), API Product, Developer, and App.
3. Verify routing and optional Cloud Logging with `test/smoke.sh` and `curl`.

Let's get started!

---

## Authenticate to Google Cloud

Ensure you have an active Google Cloud account selected in Cloud Shell. Follow the prompts to authenticate.

```sh
gcloud auth login
```

---

## Set your environment

Navigate to the `llm-routing` directory in Cloud Shell.

```sh
cd llm-routing
```

Edit `env.sh` and set your environment variables:

Click <walkthrough-editor-open-file filePath="llm-routing/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Note on `VERTEXAI_REGION`: Vertex AI OpenAI-compatible chat completions are available in supported regions listed in [Vertex AI locations](https://docs.cloud.google.com/vertex-ai/docs/general/locations#available-regions) (for example, `us-central1`, `us-east1`, `us-east4`, `europe-west1`, `europe-west4`, `asia-northeast1`).

Source `env.sh`:

```sh
source ./env.sh
```

---

## Ensure Vertex AI and Cloud Logging are enabled

```sh
gcloud services enable aiplatform.googleapis.com logging.googleapis.com --project "$PROJECT_ID"
```

---

## Deploy Apigee configurations

Run the self-contained deployment script:

```bash
./deploy-llm-routing.sh
```

Export the `APIKEY` printed by the script.

---

## Verification

Run the zero-dependency CLI smoke tests (covers API key validation, OAS validation, live Vertex AI routing, and `PostClientFlow` Cloud Logging):

```bash
./test/smoke.sh
```

You can also invoke each provider directly with `curl`:

### Google Vertex AI (Gemini)

```sh
curl --location "https://$APIGEE_HOST/v1/samples/llm-routing/chat/completions" \
  --header "Content-Type: application/json" \
  --header "x-llm-provider: google" \
  --header "x-logpayload: false" \
  --header "x-apikey: $APIKEY" \
  --data "{\"model\": \"google/${GEMINI_MODEL_ID}\", \"messages\": [{\"role\": \"user\", \"content\": [{\"type\": \"text\", \"text\": \"Suggest three names for a flower shop.\"}]}], \"stream\": false}"
```

### Mistral

```sh
curl --location "https://$APIGEE_HOST/v1/samples/llm-routing/chat/completions" \
  --header "Content-Type: application/json" \
  --header "x-llm-provider: mistral" \
  --header "x-logpayload: false" \
  --header "x-apikey: $APIKEY" \
  --data '{"model": "open-mistral-nemo", "messages": [{"role": "user", "content": [{"type": "text", "text": "Suggest few names for a flower shop"}]}], "max_tokens": 250, "stream": false}'
```

### HuggingFace

```sh
curl --location "https://$APIGEE_HOST/v1/samples/llm-routing/chat/completions" \
  --header "Content-Type: application/json" \
  --header "x-llm-provider: huggingface" \
  --header "x-logpayload: false" \
  --header "x-apikey: $APIKEY" \
  --data '{"model": "Meta-Llama-3.1-8B-Instruct", "messages": [{"role": "user", "content": [{"type": "text", "text": "Suggest few names for a flower shop"}]}], "max_tokens": 250, "stream": false}'
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and verified the Apigee LLM Routing proxy. You can now continue with the [notebook](https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/llm-routing/llm_routing_v1.ipynb) to test with the OpenAI and LangChain SDKs.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Source `env.sh` and run:

```bash
./clean-up-llm-routing.sh
```
