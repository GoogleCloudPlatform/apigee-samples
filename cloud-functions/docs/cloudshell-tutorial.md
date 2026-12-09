# Sample to use Cloud Function from an Apigee Proxy

---
This sample demonstrates how to connect to a private Cloud Function (2nd gen) from an Apigee proxy using `GoogleIDToken` authentication, deployed from an Apigee Feature Template with `gcloud`.

Let's get started!

---

## Verify that you are logged in

```sh
gcloud auth login
```

---

## Set up the environment

Navigate to the `cloud-functions` directory:

```sh
cd cloud-functions
```

Edit `env.sh` to set `APIGEE_PROJECT`, `APIGEE_ENV`, `APIGEE_HOST`, `CLOUD_FUNCTIONS_REGION`, and `CLOUD_FUNCTIONS_PROJECT`.

Click <walkthrough-editor-open-file filePath="cloud-functions/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Source `env.sh`:

```sh
source ./env.sh
```

---

## Deploy the Cloud Function and Apigee Proxy

You can deploy both service accounts, the private `nodejs22` Cloud Function, the IAM invoker binding, and the `cloud-function-http-trigger` Apigee proxy (plus smoke tests) with a single command:

```sh
./deploy-cloud-functions.sh
```

Or review the proxy template files directly:

* <walkthrough-editor-open-file filePath="cloud-functions/template.yaml">template.yaml</walkthrough-editor-open-file>
* <walkthrough-editor-open-file filePath="cloud-functions/features/cloud-functions.yaml">features/cloud-functions.yaml</walkthrough-editor-open-file>

---

## Invoke the Apigee Proxy

Send a `GET` request to the deployed proxy:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/cloud-function-http-trigger/hello-sample"
```

You should see `200 OK` with `Hello, World!` and an `apiproxy` response header. Requests to any other path return `404 Not Found` with a JSON error payload.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have deployed an Apigee proxy that authenticates to a private Cloud Function (2nd gen) using distinct service accounts and `GoogleIDToken`.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove the Apigee proxy, Cloud Function, and both service accounts:

```bash
./clean-cloud-functions.sh
```
