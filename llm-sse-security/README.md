# Apigee with Streaming server-sent events

This sample demonstrates securing Vertex AI Server-Sent Events (SSE) streams in Apigee using `EventFlow` and Apigee's out-of-the-box `SanitizeModelResponse` policy backed by [Model Armor](https://cloud.google.com/security-command-center/docs/model-armor-overview). For background on SSE support, see [Server-Sent Events in Apigee](https://cloud.google.com/apigee/docs/api-platform/develop/server-sent-events).

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-sse-security.yaml`) and deployed directly with `gcloud`.

![architecture](./images/arch.png)

## Components

- `template.yaml`: Proxy template defining base path `/v1/samples/llm-sse-security` and the Vertex AI target with `GoogleAccessToken` authentication
- `features/llm-sse-security.yaml`: Feature enforcing API key verification (`VA-Key`), KVM template lookup (`KVM-GetModelArmorConfig`), missing-config guard (`RF-MissingModelArmorConfig`), Vertex AI region validation (`RF-InvalidRegion`), upstream `x-apikey` stripping (`AM-StripApiKey`), rolling-window SSE response parsing (`JS-Parse-Events`), Model Armor response screening (`SMR-SanitizeModelResponse`), fail-closed redaction and stream halting (`JS-SetErrorEvent`), and `DefaultFaultRule` sanitization (`AM-HandleFault`)
- `deploy-llm-sse-security.sh`: Self-contained script configuring the least-privilege service account, KVM, proxy via `gcloud`, API product, developer, and app
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test covering auth, region validation, safe SSE streaming, and Model Armor response redaction
- `clean-up-llm-sse-security.sh`: Idempotent cleanup script removing the app, developer, product, KVM, proxy, and service account

## Pre-Requisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Enable Vertex AI (`aiplatform.googleapis.com`) and Model Armor (`modelarmor.googleapis.com`) in your project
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
   - [apigeecli](https://github.com/apigee/apigeecli) (installed automatically if missing; used only for KVM, product, developer, and app management)
   - `curl` and `jq`

## Get started

Proceed to the [notebook](llm_sse_security_v1.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to deploy and test the sample.

After deployment, export `APIKEY` and run the CLI smoke tests:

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
