# Deploy Apigee Proxy using Feature Templates (YAML), gcloud, and Cloud Build

This sample demonstrates how to deploy an Apigee API proxy authored as an Apigee Feature Template (`template.yaml` and `features/hello-cicd.yaml`) using [Cloud Build](https://cloud.google.com/build/docs/overview) and `gcloud apigee` without Maven, `apigeecli`, or Node.js dependencies.

Works on Apigee X and Apigee Hybrid.

For the legacy Maven-based pipeline, see [deploy-apigee-proxy](../deploy-apigee-proxy/).

## Components

* `template.yaml`: Proxy template exposing `/v1/samples/hello-cicd-yaml` with a parameterized `TargetUrl` (`https://mocktarget.apigee.net/json` by default).
* `features/hello-cicd.yaml`: Feature definition configuring strict TLS target routing, response security headers (`X-Content-Type-Options: nosniff`, `Cache-Control: no-store`), and a sanitized `DefaultFaultRule`.
* `cloudbuild.yaml`: Four-step Cloud Build pipeline that stages the parameterized template, imports a new proxy revision with `gcloud apigee apis import --from-template`, deploys and waits for `READY` state with `gcloud apigee apis deploy`, and runs `./test/smoke.sh` when `_APIGEE_HOST` is provided.
* `deploy-apigee-proxy-yaml.sh`: Convenience script that enables Cloud Build if needed and triggers `gcloud builds submit`.
* `test/smoke.sh`: Zero-dependency `curl` test verifying HTTP `200`, JSON output, and response security headers.
* `clean-up-deploy-apigee-proxy-yaml.sh`: Pure `gcloud` idempotent cleanup script that removes active deployments and deletes `sample-hello-cicd-yaml`.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to enable Cloud Build, grant IAM roles to the Cloud Build service account, submit Cloud Build jobs, and manage Apigee proxies
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`

## Quickstart with Cloud Shell
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=deploy-apigee-proxy-yaml/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `deploy-apigee-proxy-yaml`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/deploy-apigee-proxy-yaml
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST` (and optionally `TARGET_URL`), then source it:

```bash
source ./env.sh
```

3. Enable the Cloud Build API and grant the Apigee API Admin role to your Cloud Build service account (`$CLOUD_BUILD_SA`, or `${PROJECT_NUMBER}@cloudbuild.gserviceaccount.com` on older projects):

```bash
gcloud services enable cloudbuild.googleapis.com --project="$PROJECT"

gcloud projects add-iam-policy-binding "$PROJECT" \
  --member="serviceAccount:$CLOUD_BUILD_SA" \
  --role="roles/apigee.apiAdminV2"
```

4. Submit the Cloud Build pipeline (using the helper script or `gcloud builds submit` directly):

```bash
./deploy-apigee-proxy-yaml.sh
```

Or run `gcloud builds submit` directly with custom substitutions:

```bash
gcloud builds submit \
  --project="$PROJECT" \
  --config=cloudbuild.yaml \
  --substitutions="_APIGEE_ENV=$APIGEE_ENV,_APIGEE_HOST=$APIGEE_HOST,_TARGET_URL=$TARGET_URL" \
  .
```

## Testing the Proxy

Cloud Build runs `./test/smoke.sh` automatically when `_APIGEE_HOST` is provided. You can also re-run the test locally:

```bash
./test/smoke.sh
```

Or invoke the proxy directly with `curl`:

```bash
curl -i "https://${APIGEE_HOST}/v1/samples/hello-cicd-yaml"
```

## Cleanup

To undeploy and delete `sample-hello-cicd-yaml`, source `env.sh` and run:

```bash
./clean-up-deploy-apigee-proxy-yaml.sh
```
