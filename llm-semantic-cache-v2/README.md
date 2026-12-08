# LLM Serving with Apigee

## [Semantic Cache Sample](llm_semantic_cache_v2.ipynb)

This sample performs semantic cache lookups for LLM responses using Apigee's `SemanticCacheLookup` and `SemanticCachePopulate` policies backed by Vertex AI Vector Search. It compares the vector proximity of incoming prompts against prior requests using a configurable similarity score threshold.

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-semantic-cache.yaml`) and deployed directly with `gcloud`.

[![architecture](./images/arch-1.png)](llm_semantic_cache_v2.ipynb)

## Components

- `template.yaml`: Proxy template defining base path `/v2/samples/llm-semantic-cache` and all configurable Vertex AI and Vector Search parameters
- `features/llm-semantic-cache.yaml`: Feature definition containing `SCL-Semantic-Cache-Lookup`, `SCP-Semantic-Cache-Populate`, the Vertex AI target endpoint, and `DefaultFaultRule` sanitization (`AM-HandleFault`)
- `cleanup-semantic-cache-v1/`: Application Integration workflow for periodic cleanup of expired Vector Search data points
- `deploy-llm-semantic-cache-v2.sh`: Renders template parameters in a temporary directory, deploys the proxy with `gcloud`, and deploys the Application Integration cleanup workflow
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test comparing cold and semantically equivalent follow-up requests
- `undeploy-llm-semantic-cache-v2.sh`: Idempotent cleanup script removing the proxy, cleanup integration, and Vector Search resources

## Benefits of a Semantic Cache Layer with Apigee

- **Reduced response times**: Serves semantically similar queries directly from Apigee's cache layer without invoking the LLM backend.
- **Improved efficiency**: Minimizes redundant model invocations and lowers token costs.
- **Scalability**: Uses Apigee's managed distributed cache alongside Vertex AI Vector Search.

## Prerequisites

1. Provisioned Apigee X organization with external access configured
2. Deployed Vertex AI Vector Search index (`semantic-cache-index`) and public index endpoint (`semantic-cache-index-endpoint`) in the same region as your Apigee instance (see [Cloud Shell tutorial](docs/cloudshell-tutorial.md))
3. `gcloud` (with `gcloud apigee apis import --from-template` and `gcloud beta apigee apis deploy --service-account`), `curl`, `jq`, and `awk` available on `$PATH` (Cloud Shell includes these)

## Get started

Proceed to the [notebook](llm_semantic_cache_v2.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to provision Vector Search, deploy the proxy, and test the sample.

After deployment, you can also run the CLI smoke tests:

```bash
./test/smoke.sh
```

## Cleanup

Source `env.sh` and run:

```bash
./undeploy-llm-semantic-cache-v2.sh
```
