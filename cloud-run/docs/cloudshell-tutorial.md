# Sample to use Cloud Run Service from an Apigee Proxy

---
This sample demonstrates how to invoke a private Cloud Run service from an Apigee proxy using `GoogleIDToken` authentication, deployed from an Apigee Feature Template with `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `cloud-run` directory in Cloud Shell:

```sh
cd cloud-run
```

Edit the provided sample `env.sh` file, and set the environment variables there.

Click <walkthrough-editor-open-file filePath="cloud-run/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then source `env.sh` in Cloud Shell:

```sh
source ./env.sh
```

---

## Deploy Cloud Run Service and Apigee Proxy

Run the deployment script to deploy the private Cloud Run service (`--no-allow-unauthenticated`), create the `run-mock-target-sa` service account with `roles/run.invoker`, import and deploy the `sample-cloud-run` Apigee proxy from `template.yaml`, and execute the smoke tests:

```sh
./deploy-cloud-run.sh
```

### Test the API

Verify the proxy connects to the private Cloud Run service using its attached service account ID token:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/cloud-run-sample"
```

You should receive `200 OK` with the body `Mocktarget Service`.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have deployed an Apigee proxy that authenticates to a private Cloud Run service using `GoogleIDToken`.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To clean up the Apigee proxy, Cloud Run service, and service account, source `env.sh` and run:

```bash
./clean-up-cloud-run.sh
```
