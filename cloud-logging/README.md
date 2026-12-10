# Cloud Logging

This sample shows how to write structured JSON log messages asynchronously from an Apigee API proxy into [Google Cloud Logging](https://cloud.google.com/logging/docs/overview) using the `MessageLogging` policy in `PostClientFlow`, authored as an Apigee Feature Template (`template.yaml` and `features/cloud-logging.yaml`) and deployed with `gcloud`.

Works on Apigee X and Apigee Hybrid.

## How It Works

* The proxy forwards requests to `https://mocktarget.apigee.net/json` and adds an `apiproxy` response header with the proxy name and revision.
* In `PostClientFlow` (after the response is sent to the client so log writes add zero client latency), `ML-CloudLogging` writes a structured JSON entry to `projects/<PROJECT>/logs/apigee`.
* The proxy authenticates to Cloud Logging using an attached Google Cloud service account (`example-cloudlogger-sa-<id>`) granted `roles/logging.logWriter`.

## Screencast

[![Cloud Logging via PostClientFlow video walkthrough](https://img.youtube.com/vi/p-ZbUExQgzw/0.jpg)](https://www.youtube.com/watch?v=p-ZbUExQgzw)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`
   * `awk`
4. Ensure your Google Cloud account has permissions to create service accounts, manage project IAM bindings, enable/check `logging.googleapis.com`, and deploy Apigee proxies (`roles/iam.serviceAccountCreator`, `roles/resourcemanager.projectIamAdmin`, `roles/apigee.apiAdminV2`, or Editor/Owner).

## Quickstart with Cloud Shell
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=cloud-logging/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `cloud-logging`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/cloud-logging
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```bash
source ./env.sh
```

3. Optionally verify your IAM roles and that `logging.googleapis.com` is enabled:

```bash
./check-role.sh
./check-required-services.sh
```

4. Create the service account, grant `roles/logging.logWriter`, import and deploy `sample-cloud-logging` from `template.yaml`, and run the tests:

```bash
./deploy-cloud-logging.sh
```

To redeploy after editing `template.yaml` or `features/cloud-logging.yaml`, run `./redeploy-bundle.sh` (which reuses the existing service account).

## Test the API and Cloud Logging

Re-run the test suite (which verifies both the proxy response and log delivery in Cloud Logging):

```bash
./test/smoke.sh
```

Or test manually:

```bash
curl -i "https://$APIGEE_HOST/v1/samples/cloud-logging"
gcloud logging read "logName=projects/$PROJECT/logs/apigee" --project="$PROJECT" --limit=5
```

Feel free to inspect the entries in the [Logs Explorer UI](https://console.cloud.google.com/logs/query).

## Cleanup

To undeploy and delete the proxy, remove the `roles/logging.logWriter` bindings, and delete the sample service account, source `env.sh` and run:

```bash
./clean-up-cloud-logging.sh
```
