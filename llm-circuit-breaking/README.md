# **LLM Serving with Apigee**

## [Circuit Breaking Sample](llm_circuit_breaking.ipynb)

Circuit breaking with Apigee helps serve Large Language Models (LLMs) reliably by preventing `429` HTTP errors when a primary Vertex AI project or region reaches its quota limit. When the primary target returns an error, Apigee retries the request against a secondary target pool and opens a rolling-window circuit breaker so subsequent traffic routes directly to the secondary pool until the window resets.

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-circuit-breaking.yaml`) and deployed directly with `gcloud` and the Apigee REST API (no `apigeecli` required).

[![architecture](./images/llm-circuit-breaking.png)](llm_circuit_breaking.ipynb)

## Components

- `template.yaml`: Proxy template defining `ProjectP1`, `ProjectP2`, `RegionP1`, and `RegionP2` parameters and conditional `RouteRule` selection (`primary` vs `secondary`)
- `features/llm-circuit-breaking.yaml`: Reusable feature providing path validation (`RF-InvalidModelId`), rolling-window quota circuit breaking (`Q-LLM-Failover`, `Q-LLM-Failover-Counter`), inline secondary failover retry (`SC-Secondary`, `AM-Secondary-Retry`), streaming-enabled primary and secondary targets, analytics capture (`DC-Collect`), and sanitized `DefaultFaultRule` handling (`AM-HandleFault`)
- `deploy-llm-circuit-breaking.sh`: Pure `gcloud` and `curl` deployment script creating the 3 Data Collectors, `LLM Target Report`, and deploying the proxy from a temporary rendered template
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test verifying model validation, Vertex AI `generateContent` and `streamGenerateContent` calls, and analytics resources
- `undeploy-llm-circuit-breaking.sh`: Idempotent cleanup script removing the proxy, custom report, Data Collectors, and optional `ai-queue` Cloud Tasks queue

## Circuit Breaking Benefits

1. **Improved fault tolerance**: The multi-pool architecture with inline failover retry and circuit breaking keeps LLM traffic serving when the primary endpoint hits quota limits or errors.
2. **Data-driven capacity planning**: Custom Data Collectors (`dc_target_pool`, `dc_balanced_target_project`, `dc_balanced_target_region`) and `LLM Target Report` show how traffic distributes across primary and secondary pools.
3. **Multitenancy**: Apigee decouples client applications from backend GCP project and region tenancy pools.
4. **Centralized monitoring and analytics**: Track quota exhaustion, failover frequency, and pool utilization in Apigee Analytics.

## Prerequisites

1. Provisioned Apigee X organization with external access configured
2. Vertex AI (`aiplatform.googleapis.com`) and Cloud Tasks (`cloudtasks.googleapis.com`, for burst testing in the notebook) enabled in your project
3. `gcloud` (with `gcloud apigee apis import --from-template`), `curl`, `jq`, and `awk` available on `$PATH` (Cloud Shell includes these)

## Get started

Proceed to the [notebook](llm_circuit_breaking.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to deploy and test the sample.

After deployment, you can also run the CLI smoke tests:

```bash
source ./env.sh
./deploy-llm-circuit-breaking.sh
./test/smoke.sh
```

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./undeploy-llm-circuit-breaking.sh
```
