# llm-security V2

This sample secures Vertex AI LLM prompts and responses with [Model Armor](https://docs.cloud.google.com/model-armor/overview) using Apigee's out-of-the-box [SanitizeUserPrompt](https://docs.cloud.google.com/apigee/docs/api-platform/reference/policies/sanitize-user-prompt-policy) and [SanitizeModelResponse](https://docs.cloud.google.com/apigee/docs/api-platform/reference/policies/sanitize-llm-response-policy) policies.

The proxy is defined with Apigee Feature Templates (`template.yaml`, `features/llm-security.yaml`, and `features/model-armor.yaml`) and deployed directly with `gcloud`. The reusable `features/model-armor.yaml` feature replaces the legacy `ModelArmor-v2` Shared Flow and enforces fail-closed Model Armor checks.

![architecture](./images/arch.png)

This sample differs from the related [llm-security](../llm-security/) sample in how calls to Model Armor are made. This sample uses purpose-built Apigee Model Armor policies; `llm-security` uses a `ServiceCallout`.

## Components

- `template.yaml`: Proxy template defining base path `/v2/samples/llm-security`, CORS preflight routing, and feature composition
- `features/llm-security.yaml`: Feature enforcing CORS, API key verification (`VA-Key`), strict OpenAPI request schema validation (`OAS-Verify` with embedded `oas://spec.yaml`), Vertex AI region validation (`RF-InvalidRegion`), prompt and response extraction, upstream `x-apikey` stripping, and `DefaultFaultRule` sanitization (`AM-HandleFault`)
- `features/model-armor.yaml`: Reusable Model Armor feature loading the template ID from KVM (`KVM-GetModelArmorConfig`), running fail-closed `SUP-Sanitize-User-Prompt` and `SMR-Sanitize-Model-Response`, and mapping matched safety filters to sanitized responses in `FaultRules`
- `deploy-llm-security-v2.sh`: Self-contained script configuring the least-privilege service account, KVM, proxy via `gcloud`, API product, developer, and app
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test covering auth, strict schema enforcement, region validation, safe prompt generation, and Model Armor interception
- `clean-up-llm-security-v2.sh`: Idempotent cleanup script removing the app, developer, product, KVM, proxy, and service account

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)

2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access)
   for API traffic to your Apigee X instance

3. Enable Vertex AI and Model Armor in your project:

   ```sh
   PROJECT_ID=<project-id>
   gcloud services enable modelarmor.googleapis.com --project="$PROJECT_ID"
   gcloud services enable aiplatform.googleapis.com --project="$PROJECT_ID"
   ```

4. _Optionally_, if you are using Private Google Access and Private Service Connect, or have regional data residency requirements, configure the regional Model Armor endpoint override (see [data residency](https://docs.cloud.google.com/model-armor/data-residency)):

   ```sh
   MODEL_ARMOR_REGION=<region>
   gcloud config set api_endpoint_overrides/modelarmor "https://modelarmor.$MODEL_ARMOR_REGION.rep.googleapis.com/"
   ```

5. Create a Model Armor template:

   ```sh
   PROJECT_ID=<project-id>
   MODEL_ARMOR_REGION=<region>
   TEMPLATE_ID=apigee-modelarmor-template

   gcloud model-armor templates create -q --location "$MODEL_ARMOR_REGION" "$TEMPLATE_ID" --project="$PROJECT_ID" \
     --basic-config-filter-enforcement=enabled \
     --pi-and-jailbreak-filter-settings-enforcement=enabled \
     --pi-and-jailbreak-filter-settings-confidence-level=LOW_AND_ABOVE \
     --malicious-uri-filter-settings-enforcement=enabled \
     --rai-settings-filters='[
         {
             "filterType": "HATE_SPEECH",
             "confidenceLevel": "MEDIUM_AND_ABOVE"
         },
         {
             "filterType": "HARASSMENT",
             "confidenceLevel": "MEDIUM_AND_ABOVE"
         },
         {
             "filterType": "SEXUALLY_EXPLICIT",
             "confidenceLevel": "MEDIUM_AND_ABOVE"
         }
     ]'
   ```

6. Make sure the following tools are available on `$PATH` (Cloud Shell includes these):
   - `gcloud` (with `gcloud apigee apis import --from-template` and `gcloud beta apigee apis deploy --service-account`)
   - `apigeecli` (installed automatically if not present; used only for KVM, product, developer, and app management)
   - `curl`, `jq`, and `awk`

## Get started

Proceed to the [notebook](llm_security_v2.ipynb) or the [Cloud Shell tutorial](docs/cloudshell-tutorial.md) to set up and test the sample.

## Manual Setup instructions

1. Edit `env.sh`, configure your environment variables, and source it:

   ```bash
   source ./env.sh
   ```

2. Deploy the service account, KVM, API proxy, product, developer, and app:

   ```bash
   ./deploy-llm-security-v2.sh
   ```

3. Export the printed `APIKEY` and run the CLI smoke tests:

   ```bash
   export APIKEY=<your-apikey>
   ./test/smoke.sh
   ```

## Manual Cleanup instructions

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-llm-security-v2.sh
```
