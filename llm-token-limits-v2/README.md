# LLM Serving with Apigee

## [Token Limits Sample v2](llm_token_limits_v2.ipynb)

Every interaction with an LLM consumes tokens. LLM token management provides platform-level control and visibility over token consumption across LLM providers and consumers.

Apigee API Products let you manage token usage by setting tiered limits on the number of tokens consumed per LLM consumer. This sample uses Apigee's `LLMTokenQuota` policy and Apigee Feature Templates (`template.yaml` and `features/llm-token-limits.yaml`) to enforce tiered token quotas in real time and capture token metrics for analytics. For details on AI Product configuration, see [Create API products](https://docs.cloud.google.com/apigee/docs/api-platform/publish/create-api-products#llmoperations).

[![architecture](./images/ai-product.png)](llm_token_limits_v2.ipynb)

This sample differs from the related [llm-token-limits](../llm-token-limits/) sample in how the quota is configured within the proxy. This sample uses the purpose-built `LLMTokenQuota` policy; the v1 sample uses the standard `Quota` policy. See the [LLMTokenQuota policy reference](https://docs.cloud.google.com/apigee/docs/api-platform/reference/policies/llm-token-quota-policy) for details.

## Components

- `template.yaml`: Proxy template defining base path `/v2/samples/llm-token-limits`, target routing, and the `VertexRegion` parameter
- `features/llm-token-limits.yaml`: Feature definition containing API key verification, `x-apikey` header stripping, model extraction, `LLMTokenQuota` enforcement and counting, `DataCapture`, and sanitized `FaultRules` / `DefaultFaultRule` handling
- Tiered AI Product LLM operation configs ([Bronze](./aiproduct-bronze.json) at 2,000 tokens and [Silver](./aiproduct-silver.json) at 5,000 tokens per 5 minutes for `gemini-2.5-flash`)
- `deploy-llm-token-limits-v2.sh`: Deploys the proxy from the feature template with `gcloud` and provisions Data Collectors, Custom Report, AI Products, Developer, and App with `apigeecli`
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test suite verifying API key auth, Bronze tier quota enforcement, and Silver tier isolation
- `undeploy-llm-token-limits-v2.sh`: Idempotent cleanup script removing all sample resources

## Benefits of Token Limits with AI Products

Creating Product tiers within Apigee allows differentiated token quotas for each consumer:

- **Control token allocation**: Prioritize resources for high-priority consumers by allocating higher token quotas to their tiers while managing platform-wide budgets across LLM providers.
- **Tiered AI products**: Use granular token quotas per product tier to manage costs and provide a multi-tenant AI gateway experience.

## Prerequisites

1. Provisioned Apigee X organization with external access configured
2. Vertex AI API (`aiplatform.googleapis.com`) enabled in your Google Cloud project
3. `gcloud` (with `gcloud apigee apis import --from-template` support), `curl`, `jq`, and `awk` available on `$PATH` (Cloud Shell includes these; `apigeecli` is installed automatically if not present for non-proxy resources)

## Get started

Follow the [notebook](llm_token_limits_v2.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to deploy and test the sample.

You can also run the CLI smoke tests directly after sourcing `env.sh` and running `./deploy-llm-token-limits-v2.sh`:

```bash
BRONZE_KEY="<BRONZE_KEY>" SILVER_KEY="<SILVER_KEY>" ./test/smoke.sh
```

Note that `./test/smoke.sh` intentionally exhausts the Bronze key's 2,000-token 5-minute window to verify HTTP `429` enforcement.

## Cleanup

Source `env.sh` and run:

```bash
./undeploy-llm-token-limits-v2.sh
```
