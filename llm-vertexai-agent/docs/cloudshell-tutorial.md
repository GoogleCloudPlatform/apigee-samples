# llm-vertexai-agent

---

This sample deploys an Apigee proxy defined with Apigee Feature Templates (`template.yaml` and `features/llm-vertexai-agent.yaml`) and configures it as an OpenAPI tool in [Conversational Agents](https://cloud.google.com/dialogflow/cx/docs).

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Enable Vertex AI and Dialogflow in your project

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `llm-vertexai-agent` directory in Cloud Shell:

```sh
cd llm-vertexai-agent
```

Edit `env.sh` and set your environment variables:

Click <walkthrough-editor-open-file filePath="llm-vertexai-agent/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Source `env.sh`:

```sh
source ./env.sh
```

---

## Deploy Apigee configurations

Run the self-contained deployment script:

```bash
./deploy-llm-vertexai-agent.sh
```

Export the `APIKEY` printed by the script.

---

## Verification

Run the CLI smoke tests:

```bash
./test/smoke.sh
```

You can also query the catalog directly with `curl`:

```sh
curl --location "https://$APIGEE_HOST/v1/samples/llm-vertexai-agent/products" \
  -H "x-apikey: $APIKEY"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and verified the Apigee proxy for Conversational Agents. Continue with the [notebook](https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/llm-vertexai-agent/llm_vertexai_agent.ipynb) to configure and test the agent tool.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Source `env.sh` and run:

```bash
./clean-up-llm-vertexai-agent.sh
```
