# Logging

This sample creates and deploys an LLM proxy that asynchronously logs prompts and candidate responses to Google Cloud Logging in `PostClientFlow`. The proxy is defined with modular Apigee Feature Templates (`template.yaml` and `features/*.yaml`) and deployed directly with `gcloud`.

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

### 4. Enable the services required to deploy this sample

```sh
gcloud services enable aiplatform.googleapis.com logging.googleapis.com --project <walkthrough-project-id/>
```

## Set environment variables

### 1. Edit the following variables in the `env.sh` file

Open the environment variables file <walkthrough-editor-open-file filePath="llm-logging/env.sh">env.sh</walkthrough-editor-open-file> and set the following variables:

- Set <walkthrough-editor-select-regex filePath="llm-logging/env.sh" regex="APIGEE_PROJECT_ID_TO_SET">APIGEE_PROJECT</walkthrough-editor-select-regex>. The value should be `<walkthrough-project-id/>`.
- Set <walkthrough-editor-select-regex filePath="llm-logging/env.sh" regex="PROJECT_P1_TO_SET">PROJECT_P1</walkthrough-editor-select-regex>. The project used as the primary Vertex AI target. It can be `<walkthrough-project-id/>` or a different project with Gemini quota.
- Set <walkthrough-editor-select-regex filePath="llm-logging/env.sh" regex="REGION_P1_TO_SET">REGION_P1</walkthrough-editor-select-regex>. The region used for the primary Vertex AI target.
- Set <walkthrough-editor-select-regex filePath="llm-logging/env.sh" regex="APIGEE_HOST_TO_SET">APIGEE_HOST</walkthrough-editor-select-regex> of your Apigee instance. For example, `my-test.nip.io`.
- Set <walkthrough-editor-select-regex filePath="llm-logging/env.sh" regex="APIGEE_ENV_TO_SET">APIGEE_ENV</walkthrough-editor-select-regex> to deploy the sample Apigee artifacts. For example, `dev-env`.

### 2. Source environment variables

```sh
cd llm-logging && source ./env.sh
```

## Deploy sample artifacts

### Execute deployment script

`deploy-llm-logging.sh` creates the `ai-logger` service account (if not already present), grants `roles/logging.logWriter` and `roles/iam.serviceAccountUser`, and deploys the proxy from `template.yaml` using `gcloud`:

```sh
./deploy-llm-logging.sh
```

## Verification

Run the automated smoke test (which invokes Vertex AI and verifies both prompt and candidate logs in Cloud Logging):

```sh
./test/smoke.sh
```

## Congratulations

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You're all set!

You can now go back to the [notebook](https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/llm-logging/llm_logging_v1.ipynb) to test the sample.

**Don't forget to clean up after yourself.** Execute the following script to undeploy and delete the proxy:

```sh
./undeploy-llm-logging.sh
```
