# Basic Quota

This sample shows how to implement dynamic per-app API consumption limits using Apigee's [Quota](https://cloud.google.com/apigee/docs/api-platform/reference/policies/quota-policy) and [VerifyAPIKey](https://cloud.google.com/apigee/docs/api-platform/reference/policies/verify-api-key-policy) policies, authored as an Apigee Feature Template (`template.yaml` and `features/basic-quota.yaml`) and deployed with `gcloud` (using `apigeecli` for API Product, Developer, and App CRUD).

## How It Works

* Two API Products are provisioned with different quota tiers:
  * `basic-quota-trial`: 10 requests per minute
  * `basic-quota-premium`: 1000 requests per hour
* `AM-ResolveApiKey` resolves the caller's API key from the `x-apikey` header (recommended) or `apikey` query parameter into `private.resolved_apikey`.
* `VA-VerifyKey` validates the API key and populates the product's quota attributes (`limit`, `interval`, `timeunit`).
* `Q-ImposeQuota` enforces the dynamic quota isolated per app (`verifyapikey.VA-VerifyKey.client_id`).
* `AM-SuccessfulResponse` builds a clean loopback JSON response (`createNew="true"`) showing `allowed`, `available`, and `used` counts; `AM-QuotaError` handles `QuotaViolation` faults cleanly with HTTP `429 Too Many Requests`.

## Screencast

[![Basic API Quota video walkthrough](https://img.youtube.com/vi/ep7h_tGHtiw/0.jpg)](https://www.youtube.com/watch?v=ep7h_tGHtiw)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Access to deploy proxies and create products, developers, and apps in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## Quickstart with Cloud Shell
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=basic-quota/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `basic-quota`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/basic-quota
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_HOST`, and `APIGEE_ENV`, then source it:

```bash
source ./env.sh
```

3. Deploy the Apigee proxy, API products, developer, and apps, and run the smoke tests:

```bash
./deploy-basic-quota.sh
```

## Testing the Quota Proxy

Re-run the automated smoke tests (after exporting `CLIENT_ID_1` and `CLIENT_ID_2` from the deploy script output):

```bash
./test/smoke.sh
```

Or test manually with `curl`:

```bash
# Trial tier (10 requests per minute)
curl -i -H "x-apikey: $CLIENT_ID_1" "https://$APIGEE_HOST/v1/samples/basic-quota"

# Premium tier (1000 requests per hour)
curl -i -H "x-apikey: $CLIENT_ID_2" "https://$APIGEE_HOST/v1/samples/basic-quota"
```

## Cleanup

To remove the developer apps, developer, API products, and `basic-quota` proxy, source `env.sh` and run:

```bash
./clean-up-basic-quota.sh
```
