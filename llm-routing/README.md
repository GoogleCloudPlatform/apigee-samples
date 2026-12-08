# llm-routing

This sample demonstrates how Apigee routes OpenAI-compatible chat completion requests across multiple LLM providers (Google Vertex AI, Mistral, and HuggingFace) behind a single API endpoint. Provider target URLs and upstream credentials are stored in an Apigee environment Key Value Map (KVM), API keys and request schemas are validated at the proxy boundary, and optional JSON-escaped request logging runs asynchronously in `PostClientFlow`.

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-routing.yaml`) and deployed with `gcloud` (`apigeecli` is used only for KVM, API Product, Developer, and App provisioning).

![architecture](./images/arch.jpg)

## Components

- `template.yaml`: Proxy template defining the `ApigeeHost` parameter and referencing `features/llm-routing.yaml`
- `features/llm-routing.yaml`: Feature defining the `/v1/samples/llm-routing` endpoint, `PostClientFlow` Cloud Logging (`ML-CloudLogging`), `CORS`, `VerifyAPIKey` (`VA-Key`), strict `OASValidation` (`OAS-Verify` with embedded `oas://spec.yaml`), `KVM-GetModelProviderConfig` (storing upstream secrets in `private.*`), separate `google` (`GoogleAccessToken`) and `others` targets, and sanitized `DefaultFaultRule` handling (`AM-HandleFault`)
- `config/env__envname__llm-routing-v1-modelprovider-config__kvmfile__0.json`: Seed KVM entries for `google`, `mistral`, and `huggingface`
- `config/llm-routing-product-ops.json`: Operation group configuration for `llm-routing-product`
- `deploy-llm-routing.sh`: Self-contained script configuring the service account, KVM, proxy (via `gcloud`), API Product, Developer, and App
- `test/smoke.sh`: Zero-dependency `curl`, `jq`, and `gcloud logging read` smoke test covering API key validation, OAS validation, live Vertex AI chat completions, and Cloud Logging
- `clean-up-llm-routing.sh`: Self-contained idempotent cleanup script removing all Apigee and IAM resources

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Enable Vertex AI (`aiplatform.googleapis.com`) and Cloud Logging (`logging.googleapis.com`) in your project:

   ```sh
   gcloud services enable aiplatform.googleapis.com logging.googleapis.com --project "$PROJECT_ID"
   ```

4. Optional (for external providers): create a [HuggingFace](https://huggingface.co/) Read Access Token (and accept terms for [Llama-3.1-8B-Instruct](https://huggingface.co/meta-llama/Llama-3.1-8B-Instruct)) and a [Mistral](https://console.mistral.ai/) API key
5. Ensure `gcloud`, `apigeecli`, `curl`, `jq`, and `awk` are available on `$PATH` (Cloud Shell includes `gcloud`, `curl`, `jq`, and `awk`; `deploy-llm-routing.sh` installs `apigeecli` if absent)

## Get started

Proceed to the [notebook](llm_routing_v1.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to deploy and test the sample.

After configuring `env.sh`, you can also deploy and run the CLI smoke tests directly:

```bash
source ./env.sh
./deploy-llm-routing.sh
./test/smoke.sh
```

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-llm-routing.sh
```
