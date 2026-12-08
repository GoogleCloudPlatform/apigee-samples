# Token Limits v2

This sample deploys an Apigee proxy from Apigee Feature Templates (`template.yaml` and `features/llm-token-limits.yaml`) using `gcloud`, creates tiered AI Products to limit token consumption, and captures token metrics for an Analytics report.

Let's get started!

---

## Prepare project dependencies

### 1. Select the project with an active Apigee instance

<walkthrough-project-setup></walkthrough-project-setup>

### 2. Ensure you have an active GCP account selected in the Cloud Shell

```sh
gcloud auth login
```

### 3. Set the active project in the Cloud Shell

```sh
gcloud config set project <walkthrough-project-id/>
```

---

## Set environment variables

### 1. Edit the following variables in the `env.sh` file

Open the environment variables file <walkthrough-editor-open-file filePath="llm-token-limits-v2/env.sh">env.sh</walkthrough-editor-open-file> and set the following variables:

- Set <walkthrough-editor-select-regex filePath="llm-token-limits-v2/env.sh" regex="PROJECT_ID_TO_SET">PROJECT</walkthrough-editor-select-regex>. The value should be <walkthrough-project-id/>.
- Set <walkthrough-editor-select-regex filePath="llm-token-limits-v2/env.sh" regex="REGION_TO_SET">REGION</walkthrough-editor-select-regex> to your Vertex AI region. For example, `us-central1`.
- Set <walkthrough-editor-select-regex filePath="llm-token-limits-v2/env.sh" regex="APIGEE_HOST_TO_SET">APIGEE_HOST</walkthrough-editor-select-regex> to the hostname of your Apigee environment group. For example, `my-test.nip.io`.
- Set <walkthrough-editor-select-regex filePath="llm-token-limits-v2/env.sh" regex="APIGEE_ENV_TO_SET">APIGEE_ENV</walkthrough-editor-select-regex> to the Apigee environment for the sample artifacts. For example, `dev-env`.

### 2. Source environment variables

```sh
cd llm-token-limits-v2 && source ./env.sh
```

---

## Deploy sample artifacts

### Execute deployment script

```sh
./deploy-llm-token-limits-v2.sh
```

## Congratulations

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You're all set!

You can now go back to the [notebook](https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/llm-token-limits-v2/llm_token_limits_v2.ipynb) to test the sample, or run `./test/smoke.sh` using the `BRONZE_KEY` and `SILVER_KEY` printed by the deployment script.

**Don't forget to clean up after yourself.** Execute the following script to undeploy and delete all sample resources:

```sh
./undeploy-llm-token-limits-v2.sh
```
