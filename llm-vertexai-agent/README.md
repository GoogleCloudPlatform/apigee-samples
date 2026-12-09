# llm-vertexai-agent

This sample deploys an Apigee proxy exposing an OpenAPI-validated product catalog API (`/v1/samples/llm-vertexai-agent/products` and `/v1/samples/llm-vertexai-agent/products/{id}`) and demonstrates configuring it as an OpenAPI tool in [Conversational Agents](https://cloud.google.com/dialogflow/cx/docs).

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-vertexai-agent.yaml`) and deployed with `gcloud` (`apigeecli` is used only for API Product, Developer, and App provisioning).

![architecture](./images/arch.png)

## Components

- `template.yaml`: Loopback proxy template defining `ApigeeHost` and exposing `/v1/samples/llm-vertexai-agent`
- `features/llm-vertexai-agent.yaml`: Feature providing `CORS`, `VerifyAPIKey` (`VA-Key`), strict `OASValidation` (`OAS-Verify` with embedded `oas://spec.yaml`), URI extraction (`EV-GetProductId`), isolated ES5 JavaScript catalog lookup (`JS-Products`), fresh response construction (`AM-BuildResponse` with `createNew="true"` so inbound request headers are not echoed), and sanitized `DefaultFaultRule` handling (`AM-HandleFault`)
- `config/llm-vertexai-agent-product.ops.json`: Operation group configuration for `llm-vertexai-agent-product`
- `deploy-llm-vertexai-agent.sh`: Self-contained script deploying the proxy via `gcloud` from a temporary rendered template and provisioning the API Product, Developer, and App
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test covering API key validation, OAS path/query validation, product listing, single-product lookup, and loopback header isolation
- `clean-up-llm-vertexai-agent.sh`: Self-contained idempotent cleanup script

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Enable Vertex AI (`aiplatform.googleapis.com`) and Dialogflow (`dialogflow.googleapis.com`) in your project
4. Ensure `gcloud`, `curl`, `jq`, and `awk` are available on `$PATH` (Cloud Shell includes these; `deploy-llm-vertexai-agent.sh` installs `apigeecli` if absent)

## Get started

Proceed to the [notebook](llm_vertexai_agent.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to deploy and test the sample.

After configuring `env.sh`, you can also deploy and run the CLI smoke tests directly:

```bash
source ./env.sh
./deploy-llm-vertexai-agent.sh
./test/smoke.sh
```

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-llm-vertexai-agent.sh
```
