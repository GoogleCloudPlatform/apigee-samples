# Basic Caching

---

This sample shows how to implement caching using Apigee's [ResponseCache](https://cloud.google.com/apigee/docs/api-platform/reference/policies/response-cache-policy), [PopulateCache](https://cloud.google.com/apigee/docs/api-platform/reference/policies/populate-cache-policy), and [LookupCache](https://cloud.google.com/apigee/docs/api-platform/reference/policies/lookup-cache-policy) policies defined with Apigee Feature Templates (`template.yaml` and `features/basic-caching.yaml`) and deployed with `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `basic-caching` directory:

```sh
cd basic-caching
```

Edit `env.sh` and set `PROJECT`, `APIGEE_HOST`, and `APIGEE_ENV`:

Click <walkthrough-editor-open-file filePath="basic-caching/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Source `env.sh`:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Deploy the proxy and run the CLI smoke tests:

```sh
./deploy-basic-caching.sh
```

### Test the API

Send a first request and observe `served-from-cache: false`:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/basic-caching?q=google%20cloud&country=us"
```

Send the same request again and observe `served-from-cache: true` along with the `cached-on` timestamp header:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/basic-caching?q=google%20cloud&country=us"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have implemented and verified response caching with Apigee Feature Templates!

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Source `env.sh` and run:

```bash
./clean-up-basic-caching.sh
```
