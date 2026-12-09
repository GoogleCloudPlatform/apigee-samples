# llm-function-calling

This sample deploys an Apigee proxy exposing a product catalog API (`/v1/samples/llm-function-calling/products` and `/v1/samples/llm-function-calling/products/{id}`) and demonstrates invoking it as a [Gemini function call](https://cloud.google.com/vertex-ai/generative-ai/docs/multimodal/function-calling).

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-function-calling.yaml`) and deployed with `gcloud` (`apigeecli` is used only for API Product, Developer, and App provisioning).

![architecture](./images/arch.png)

## Components

- `template.yaml`: Loopback proxy template exposing `/v1/samples/llm-function-calling`
- `features/llm-function-calling.yaml`: Feature providing `CORS`, `VerifyAPIKey` (`VA-Key`), URI extraction (`EV-GetProductId`), isolated ES5 JavaScript catalog lookup (`JS-Products`), fresh response construction (`AM-BuildResponse` with `createNew="true"` so inbound request headers are not echoed), and sanitized `DefaultFaultRule` handling (`AM-HandleFault`)
- `config/llm-function-calling-product-ops.json`: Operation group configuration for `llm-function-calling-product`
- `deploy-llm-function-calling.sh`: Self-contained script deploying the proxy via `gcloud` and provisioning the API Product, Developer, and App
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test covering API key validation, product listing, single-product lookup, missing product lookup, and loopback header isolation
- `clean-up-llm-function-calling.sh`: Self-contained idempotent cleanup script

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Enable Vertex AI (`aiplatform.googleapis.com`) in your project
4. Ensure `gcloud`, `curl`, and `jq` are available on `$PATH` (Cloud Shell includes these; `deploy-llm-function-calling.sh` installs `apigeecli` if absent)

## Get started

Proceed to the [notebook](llm_function_calling.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to deploy and test the sample.

After configuring `env.sh`, you can also deploy and run the CLI smoke tests directly:

```bash
source ./env.sh
./deploy-llm-function-calling.sh
./test/smoke.sh
```

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-llm-function-calling.sh
```
