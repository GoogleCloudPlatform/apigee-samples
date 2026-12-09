# Data De-Identification in Apigee

<!-- cspell:ignore Deidentify -->

This sample demonstrates how to invoke [Cloud Data Loss Prevention (Sensitive Data Protection)](https://cloud.google.com/dlp/docs/deidentify-sensitive-data) from an Apigee API proxy using `ServiceCallout` with `GoogleAccessToken` authentication to mask PII (emails, phone numbers, and URLs) in XML and JSON payloads.

The proxy is authored as an Apigee Feature Template (`template.yaml` and `features/data-deidentification.yaml`) with parameterized DLP template resource names (`ProjectId`, `DeidentifyTemplate1`, `DeidentifyTemplate2`) and deployed purely with `gcloud` (no `apigeecli` or `npm` required).

## How It Works

* `POST /v1/samples/data-deidentification/mask-xml`: Validates `application/xml` or `text/xml` content type (returning HTTP `415` otherwise), calls `https://dlp.googleapis.com/v2/projects/{ProjectId}/content:deidentify` over strict TLS with a service account `GoogleAccessToken`, extracts the masked payload into `private.masked_content`, and returns a clean loopback XML response (`createNew="true"`).
* `POST /v1/samples/data-deidentification/mask-json`: Validates `application/json` content type (HTTP `415` otherwise), masks via DLP, and returns a clean loopback JSON response containing `original` and `masked` fields.
* Passing `?justemail=true` selects `DeidentifyTemplate2` (email-only masking) instead of `DeidentifyTemplate1` (URL, phone, and email masking).
* Unrecognized paths return HTTP `404`.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to enable `iam.googleapis.com` and `dlp.googleapis.com`, create service accounts and IAM bindings, manage Cloud DLP de-identification templates, and deploy Apigee proxies
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## (QuickStart) Setup using Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=data-deidentification/docs/cloudshell-tutorial.md)

## Manual Setup Instructions

1. Clone the `apigee-samples` repo and switch to `data-deidentification`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/data-deidentification
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```bash
source ./env.sh
```

3. Provision the service account, IAM roles, Cloud DLP de-identification templates, deploy the proxy via `gcloud`, and run the automated smoke tests:

```bash
./setup-data-deidentification.sh
```

## Testing the Proxy

Re-run the automated smoke test suite:

```bash
./test/smoke.sh
```

Or test manually with `curl`:

```bash
# Mask URL, phone, and email in XML
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-xml" \
  -H "Content-Type: application/xml" -d @example-input.xml

# Mask only email in XML
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-xml?justemail=true" \
  -H "Content-Type: application/xml" -d @example-input.xml

# Mask URL, phone, and email in JSON
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-json" \
  -H "Content-Type: application/json" -d @example-input.json

# Mask only email in JSON
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-json?justemail=true" \
  -H "Content-Type: application/json" -d @example-input.json
```

## Redeploying Proxy Changes

After modifying `template.yaml` or `features/data-deidentification.yaml`, re-import and re-deploy reusing the existing service account and DLP templates:

```bash
./import-and-deploy.sh
```

## Cleanup

To remove the proxy, IAM bindings, service account, and sample DLP de-identification templates, source `env.sh` and run:

```bash
./clean-data-deidentification.sh
```
