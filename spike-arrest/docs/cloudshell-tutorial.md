# Spike Arrest

---

This sample shows how to protect against traffic spikes using Apigee's [SpikeArrest](https://cloud.google.com/apigee/docs/api-platform/reference/policies/spike-arrest-policy) policy, deployed from Apigee Feature Templates with `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in the Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `spike-arrest` directory in the Cloud Shell:

```sh
cd spike-arrest
```

Edit the provided sample `env.sh` file, and set the environment variables there.

Click <walkthrough-editor-open-file filePath="spike-arrest/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then, source the `env.sh` file in the Cloud Shell:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Next, create and deploy the Apigee proxy from `template.yaml` and run the smoke tests:

```sh
./deploy-spike-arrest.sh
```

This script imports the proxy from the feature template, deploys it with `gcloud`, and verifies the deployment using `./test/smoke.sh`.

### Test the APIs

The deployment script prints the proxy URL you need to run manual requests.

Set the proxy URL:

```sh
export PROXY_URL="$APIGEE_HOST/v1/samples/spike-arrest"
```

Test spike arrest by making rapid requests:

```sh
for i in {1..15}; do curl -i "https://$PROXY_URL"; sleep 0.5; done
```

You should see initial requests succeed (`200 OK`) and subsequent rapid requests fail with `429` (`Too Many Requests`) when the rate limit is exceeded.

---

## Understanding Spike Arrest

The spike arrest policy is configured with a rate of 10 requests per minute (`10pm`). This means:

- Requests are smoothed to allow 1 request every 6 seconds (60 seconds / 10)
- Requests sent faster than this rate hit the spike arrest limit
- The policy protects your backend from sudden traffic spikes

Try different request patterns:

Fast requests (will trigger spike arrest):

```sh
for i in {1..15}; do curl "https://$PROXY_URL"; done
```

Slower requests (within the limit):

```sh
for i in {1..10}; do curl "https://$PROXY_URL"; sleep 7; done
```

---

## Congratulations

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have deployed and tested a spike arrest policy in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

If you want to clean up the artifacts from this example in your Apigee Organization, first source your `env.sh` script, and then run:

```bash
./clean-up-spike-arrest.sh
```
