# llm-function-calling

---

This sample deploys an Apigee proxy defined with Apigee Feature Templates (`template.yaml` and `features/llm-function-calling.yaml`) and invokes it within a [Gemini function call](https://cloud.google.com/vertex-ai/generative-ai/docs/multimodal/function-calling) from a Python notebook using the Google Gen AI SDK.

## Steps involved

1. Ensure Authentication
2. Configure and set up environment
3. Provision and deploy Apigee artifacts
4. Verify with `test/smoke.sh` and `curl`
5. Run the Python notebook

Let's get started!

---

## Ensure Authentication

Ensure you have an active Google Cloud account selected in Cloud Shell:

```sh
gcloud auth login
```

---

## Configure and set up environment

Navigate to the `llm-function-calling` directory in Cloud Shell:

```sh
cd llm-function-calling
```

Edit `env.sh` and set your environment variables:

Click <walkthrough-editor-open-file filePath="llm-function-calling/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Source `env.sh`:

```sh
source ./env.sh
```

---

## Provision and deploy Apigee artifacts

Run the self-contained deployment script:

```bash
./deploy-llm-function-calling.sh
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
curl --silent --location "https://$APIGEE_HOST/v1/samples/llm-function-calling/products" \
  -H "x-apikey: $APIKEY" | jq
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and verified the Apigee proxy for Gemini function calling. Continue with the [notebook](https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/llm-function-calling/llm_function_calling.ipynb) to test function calling with Gemini.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Source `env.sh` and run:

```bash
./clean-up-llm-function-calling.sh
```
