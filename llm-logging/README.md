# **LLM Serving with Apigee**

## [Logging Sample](llm_logging_v1.ipynb)

Logging both prompts and candidate responses from large language models (LLMs) allows for detailed analysis and improvement of model behavior over time. Security teams can audit prompts for malicious intent, while AI practitioners can inspect generated candidates to evaluate quality and safety.

The proxy is defined with Apigee Feature Templates (`template.yaml` and modular features under `features/`) and deployed directly with `gcloud` (no `apigeecli` or separate Shared Flows required). The legacy `llm-extract-prompts-v1`, `llm-extract-candidates-v1`, and `llm-logger-v1` Shared Flows are collapsed into reusable Apigee Feature Templates with asynchronous `PostClientFlow` logging.

[![architecture](./images/llm-logging.png)](llm_logging_v1.ipynb)

## Components

- `template.yaml`: Proxy template defining `ProjectP1` and `RegionP1` parameters and composing the 4 modular features
- `features/llm-logging.yaml`: Core endpoint (`/v1/samples/llm-logging`), `PostClientFlow` logging hooks, model path validation (`RF-InvalidModelId`), Vertex AI target routing, and `DefaultFaultRule` sanitization (`AM-HandleFault`)
- `features/llm-extract-prompts.yaml`: Reusable feature extracting prompt text segments on the NIO thread via `AssignMessage`
- `features/llm-extract-candidates.yaml`: Reusable feature extracting candidate text segments on the NIO thread via `AssignMessage`
- `features/llm-logger.yaml`: Reusable feature providing JSON-escaped Cloud Logging `MessageLogging` policies (`ML-Prompt-0` through `ML-Prompt-4` and `ML-Candidate-0` through `ML-Candidate-4`)
- `deploy-llm-logging.sh`: Pure `gcloud` deployment script configuring the `ai-logger` service account and deploying the proxy from a temporary rendered template
- `test/smoke.sh`: Zero-dependency `curl`, `jq`, and `gcloud logging read` smoke test verifying model validation, Vertex AI generation, and structured Cloud Logging entries
- `undeploy-llm-logging.sh`: Pure `gcloud` idempotent cleanup script

## Benefits of Logging with Apigee and Google Cloud Logging

- **Seamless logging**: Capture prompts, candidate responses, and metadata asynchronously in `PostClientFlow` without adding client latency.
- **Scalable and secure**: Emit JSON-escaped structured logs directly to Google Cloud Logging using a least-privilege service account.

## Prerequisites

1. Provisioned Apigee X organization with external access configured
2. Vertex AI (`aiplatform.googleapis.com`) and Cloud Logging (`logging.googleapis.com`) enabled in your project
3. `gcloud` (with `gcloud apigee apis import --from-template` and `gcloud beta apigee apis deploy --service-account`), `curl`, `jq`, and `awk` available on `$PATH` (Cloud Shell includes these)

## Get started

Proceed to the [notebook](llm_logging_v1.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to deploy and test the sample.

After deployment, you can also run the CLI smoke tests:

```bash
source ./env.sh
./deploy-llm-logging.sh
./test/smoke.sh
```

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./undeploy-llm-logging.sh
```
