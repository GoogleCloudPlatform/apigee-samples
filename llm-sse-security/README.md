<!-- cspell:ignore apigeecli apikey Colab continuousscan datacapture datacollector errorevents keepalive modelarmor -->
# Streaming LLM SSE Security with Model Armor Continuous Scan

This sample demonstrates securing Vertex AI Server-Sent Events (SSE) streams in Apigee using `EventFlow` and native continuous-scan `SanitizeModelResponse` (`<ContinuousScan>true</ContinuousScan>`) backed by [Model Armor](https://cloud.google.com/security-command-center/docs/model-armor-overview). For background on SSE support, see [Server-Sent Events in Apigee](https://cloud.google.com/apigee/docs/api-platform/develop/server-sent-events).

Works on Apigee X and Apigee Hybrid 1.15+ (`EventFlow` SSE; `ContinuousScan`, `KeepAlive`, and `ErrorEvent` require Apigee X or Hybrid 1.17+).

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-sse-security.yaml`), runs entirely on native Apigee policies with zero JavaScript on the SSE hot path, and is deployed with `gcloud`.

![architecture](./images/arch.png)

## What this sample demonstrates

- **Continuous bidirectional gRPC Model Armor scanning (`ContinuousScan: true`):** Opens one persisted `StreamSanitizeModelResponse` session per SSE response. Apigee holds each SSE frame in order until Model Armor clears the accumulated text (even when a malicious URL or sensitive string spans multiple chunks), releases original SSE frames unchanged, and aborts immediately with a `steps.sanitize.model.response.FilterMatched` SSE fault frame so blocked text never reaches the client.
- **Tool and function-call scanning (`FunctionCallSource`):** Inspects Gemini `functionCall.args` payloads alongside standard text responses using native JSONPath extraction on `response.event.current.data`.
- **Stream lifecycle controls (`KeepAlive` and `ErrorEvent`):** Emits `: keep-alive` SSE heartbeats every 15 seconds during model silence and delivers a structured `event: error` JSON frame if the upstream SSE stream fails or times out mid-response.
- **Verified-event telemetry (`DataCapture`):** Runs `DC-CaptureSseEvents` after `SMR-SanitizeModelResponse` in `EventFlow` so only verified, released SSE events record `response.event.current.count` to the `dc_sse_verified_events` DataCollector.

## Components

- `template.yaml`: Proxy template defining base path `/v1/samples/llm-sse-security` and the Vertex AI target with `GoogleAccessToken` authentication.
- `features/llm-sse-security.yaml`: Feature enforcing API key verification (`VA-Key`), KVM template lookup (`KVM-GetModelArmorConfig`), missing-config guard (`RF-MissingModelArmorConfig`), Vertex AI region validation (`RF-InvalidRegion`), upstream `x-apikey` stripping (`AM-StripApiKey`), continuous-scan Model Armor response and function-call screening (`SMR-SanitizeModelResponse`), verified-event analytics capture (`DC-CaptureSseEvents`), and `DefaultFaultRule` sanitization (`AM-HandleFault`).
- `deploy-llm-sse-security.sh`: Self-contained script configuring the least-privilege service account, `dc_sse_verified_events` DataCollector, KVM, proxy via `gcloud` (including `EventFlow` `KeepAlive` and `ErrorEvent` controls), API product, developer, and app.
- `test/smoke.sh`: Automated `curl` and `jq` tests covering DataCollector setup, auth (`401`), region validation (`400`), safe SSE streaming, safe function-call streaming, and fail-closed Model Armor `ContinuousScan` blocking with `ErrorEvent` verification.
- `clean-up-llm-sse-security.sh`: Idempotent cleanup script removing the app, developer, product, KVM, proxy, DataCollector, and service account.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) or Apigee Hybrid 1.17+.
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee instance.
3. Enable Vertex AI (`aiplatform.googleapis.com`) and Model Armor (`modelarmor.googleapis.com`) in your project.
4. Create a Model Armor template:

```sh
PROJECT_ID=<project-id>
MODEL_ARMOR_REGION=<region>
TEMPLATE_ID=apigee-modelarmor-template

gcloud services enable aiplatform.googleapis.com modelarmor.googleapis.com --project="$PROJECT_ID"
gcloud config set api_endpoint_overrides/modelarmor "https://modelarmor.$MODEL_ARMOR_REGION.rep.googleapis.com/"

gcloud model-armor templates create -q --location "$MODEL_ARMOR_REGION" "$TEMPLATE_ID" --project="$PROJECT_ID" \
  --rai-settings-filters='[{ "filterType": "HATE_SPEECH", "confidenceLevel": "MEDIUM_AND_ABOVE" },{ "filterType": "HARASSMENT", "confidenceLevel": "MEDIUM_AND_ABOVE" },{ "filterType": "SEXUALLY_EXPLICIT", "confidenceLevel": "MEDIUM_AND_ABOVE" }]' \
  --basic-config-filter-enforcement=enabled \
  --pi-and-jailbreak-filter-settings-enforcement=enabled \
  --pi-and-jailbreak-filter-settings-confidence-level=MEDIUM_AND_ABOVE \
  --malicious-uri-filter-settings-enforcement=enabled
```

5. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   - [gcloud SDK](https://cloud.google.com/sdk/docs/install) (with `gcloud apigee apis import --from-template` and `gcloud beta apigee apis deploy --service-account`)
   - [apigeecli](https://github.com/apigee/apigeecli) (installed automatically if missing; used for KVM, product, developer, and app management)
   - `curl`, `jq`, and `python3`

## Quickstart with Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=llm-sse-security/docs/cloudshell-tutorial.md)

You can also follow the [Colab notebook](llm_sse_security_v1.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md).

## Deploy and test

After editing `env.sh`, deploy the sample and run the tests:

```bash
source ./env.sh
./deploy-llm-sse-security.sh
export APIKEY=<your-apikey>
./test/smoke.sh
```

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-llm-sse-security.sh
```
