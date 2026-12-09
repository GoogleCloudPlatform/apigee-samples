# Connect to Cloud Function from an Apigee Proxy

This sample demonstrates how to invoke a private Cloud Function (2nd gen) from an Apigee API proxy using `GoogleIDToken` authentication, authored as an Apigee Feature Template (`template.yaml` and `features/cloud-functions.yaml`) and deployed with `gcloud`.

In this sample, the Cloud Function runs with the identity of its own service account (`cf-apigee-sample-sa-1`), and the Apigee proxy runs with a separate invoker service account (`proxy-apigee-sample-sa-1`).

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Access to import and deploy proxies to Apigee, manage IAM service accounts, and deploy Cloud Functions (2nd gen)
3. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`
   * `awk`

## Option 1: Cloud Shell Guided Tutorial

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=cloud-functions/docs/cloudshell-tutorial.md)

## Option 2: Automated Setup in Your Terminal

1. Clone the `apigee-samples` repo and switch to `cloud-functions`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/cloud-functions
```

2. Edit `env.sh` to set `APIGEE_PROJECT`, `APIGEE_ENV`, `APIGEE_HOST`, `CLOUD_FUNCTIONS_REGION`, and `CLOUD_FUNCTIONS_PROJECT`, then source it:

```bash
source ./env.sh
```

3. Deploy both service accounts, the private Cloud Function (`nodejs22`), the IAM invoker binding, and the Apigee Feature Template proxy (plus smoke tests):

```bash
./deploy-cloud-functions.sh
```

To walk through each step individually (including unauthenticated vs. authenticated IAM verification), follow [Manual-Steps.md](./Manual-Steps.md).

## Testing the Proxy

Re-run the smoke test suite at any time:

```bash
./test/smoke.sh
```

Or test manually with `curl`:

```bash
curl -i "https://$APIGEE_HOST/v1/samples/cloud-function-http-trigger/hello-sample"
```

## Cleanup

To remove the Apigee proxy, Cloud Function, and both service accounts, source `env.sh` and run:

```bash
./clean-cloud-functions.sh
```
