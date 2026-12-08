# Logging Streaming Server-Sent Events using Apigee

---

This sample demonstrates how Apigee proxies streaming Server-Sent Events (SSE) from Vertex AI, consolidates streamed response chunks in `EventFlow`, and sends structured logs to Cloud Logging. The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-sse-logging.yaml`) and deployed with `gcloud`.

For more information, see [Streaming server-sent events](https://cloud.google.com/apigee/docs/api-platform/develop/server-sent-events).

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to enable Vertex AI and Cloud Logging APIs and manage a service account in your project
4. Tools available on `$PATH` (preconfigured in Cloud Shell):
   - [gcloud SDK](https://cloud.google.com/sdk/docs/install)
   - `curl`
   - `jq`

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in the Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `llm-sse-logging` directory in the Cloud Shell:

```sh
cd llm-sse-logging
```

Edit the provided sample `env.sh` file, and set the environment variables there.

Click <walkthrough-editor-open-file filePath="llm-sse-logging/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then, source the `env.sh` file in the Cloud Shell:

```sh
source ./env.sh
```

---

## Deploy Apigee configurations

Deploy the sample to Apigee:

```bash
./deploy-llm-sse-logging.sh
```

Verify the deployment with the smoke test suite:

```bash
./test/smoke.sh
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have deployed an Apigee proxy that streams SSE responses and writes structured logs to Cloud Logging.

You can now go back to the [notebook](../llm_sse_logging_v1.ipynb) to test the sample.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

If you want to clean up the artifacts from this example in your Apigee Organization, first source your `env.sh` script, and then run:

```bash
./clean-up-llm-sse-logging.sh
```
