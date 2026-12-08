# Composite API

This sample shows how to implement a composite API (mashup) using Apigee's [ServiceCallout](https://cloud.google.com/apigee/docs/api-platform/reference/policies/service-callout-policy), [ExtractVariables](https://cloud.google.com/apigee/docs/api-platform/reference/policies/extract-variables-policy), and [AssignMessage](https://cloud.google.com/apigee/docs/api-platform/reference/policies/assign-message-policy) policies, authored as an Apigee Feature Template and deployed with `gcloud`.

## How It Works

1. Validates that a single non-empty `near` query parameter was provided (`400 Bad Request` otherwise).
2. Calls the keyless [Open-Meteo Geocoding API](https://open-meteo.com/en/docs/geocoding-api) via `SC-Geocode` (`ServiceCallout`) to resolve the city name into coordinates.
3. Extracts `lat` and `lon` from `geocodeResponse` via `EV-Geocode` (`ExtractVariables`), returning `404 Not Found` if no matching location exists.
4. Rewrites the outbound target request via `AM-Target` (`AssignMessage`) and queries the [Open-Meteo Forecast API](https://open-meteo.com/en/docs) for the current temperature.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Access to import and deploy API proxies in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## (QuickStart) Setup using Cloud Shell

Use the following GCP Cloud Shell tutorial, and follow the instructions.

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=composite-api/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to the `composite-api` directory:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/composite-api
```

2. Edit `env.sh` and configure the following variables:

* `PROJECT`: the project where your Apigee organization is located
* `APIGEE_HOST`: the externally reachable hostname of the Apigee environment group that contains `APIGEE_ENV`
* `APIGEE_ENV`: the Apigee environment where the demo proxy should be deployed

Source `env.sh`:

```bash
source ./env.sh
```

3. Deploy the Apigee API proxy and run the smoke tests:

```bash
./deploy-composite-api.sh
```

## Testing the Proxy

You can re-run the automated smoke test suite at any time:

```bash
./test/smoke.sh
```

Or query the proxy directly with `curl`:

```bash
curl -i "https://$APIGEE_HOST/v1/samples/composite-api/temperature?near=Chicago"
```

## Cleanup

To undeploy and delete the `composite-api` API proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up-composite-api.sh
```
