# Use Cloud Run Service from an Apigee Proxy

This sample demonstrates how to invoke a private Google Cloud Run service from an Apigee API proxy using `GoogleIDToken` authentication, authored as an Apigee Feature Template (`template.yaml` and `features/cloud-run.yaml`) and deployed with `gcloud`.

## Screencast

[![Invoke Private Cloud Run Service video walkthrough](https://img.youtube.com/vi/oyFyPs0tg8Y/0.jpg)](https://www.youtube.com/watch?v=oyFyPs0tg8Y)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Access to deploy Cloud Run services, manage IAM service accounts, and import/deploy Apigee proxies
3. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `awk`

## Quickstart with Cloud Shell
Launch the interactive Cloud Shell tutorial to walk through this sample step by step:
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=cloud-run/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to the `cloud-run` directory:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/cloud-run
```

2. Edit `env.sh` and configure the following variables:

* `PROJECT`: the project where your Apigee organization and Cloud Run service are located
* `APIGEE_HOST`: the externally reachable hostname of the Apigee environment group that contains `APIGEE_ENV`
* `APIGEE_ENV`: the Apigee environment where the proxy should be deployed
* `CLOUD_RUN_REGION`: the region where the Cloud Run service will be deployed (for example, `us-central1`)
* `CLOUD_RUN_SERVICE`: the Cloud Run service name (defaults to `mock-target`)

Source `env.sh`:

```bash
source ./env.sh
```

3. Deploy the private Cloud Run service, IAM invoker service account, and Apigee proxy, then run the smoke tests:

```bash
./deploy-cloud-run.sh
```

### Optional: Deploy via Cloud Build

If you prefer triggering deployment through Cloud Build, grant the Cloud Build service account (`<PROJECT_NUMBER>-compute@developer.gserviceaccount.com`) `roles/apigee.admin`, `roles/run.admin`, `roles/iam.serviceAccountUser`, and `roles/iam.serviceAccountAdmin`, then submit `cloudbuild.yaml`:

```bash
gcloud builds submit --config cloudbuild.yaml . \
  --substitutions="_SERVICE=$CLOUD_RUN_SERVICE,_REGION=$CLOUD_RUN_REGION,_APIGEE_TEST_ENV=$APIGEE_ENV"
```

## Test the API

Re-run the smoke tests at any time:

```bash
./test/smoke.sh
```

Or call the proxy directly with `curl`:

```bash
curl -i "https://$APIGEE_HOST/v1/samples/cloud-run-sample"
```

## Cleanup

To remove the Apigee proxy, Cloud Run service, and invoker service account, source `env.sh` and run:

```bash
./clean-up-cloud-run.sh
```
