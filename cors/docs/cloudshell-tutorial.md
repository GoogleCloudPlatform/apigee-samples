# CORS Security

---

This sample deploys `sample-cors` from Apigee Feature Templates (`template.yaml` and `features/cors.yaml`) using `gcloud`, exposing `/v1/samples/cors/enabled` (with Apigee's CORS policy) and `/v1/samples/cors/nocors` (without CORS).

Let's get started!

---

## Setup instructions

1. Navigate to the `cors` directory in Cloud Shell:

```sh
cd cors
```

2. Ensure you have an active GCP account selected:

```sh
gcloud auth login
```

3. Edit `env.sh` and set `PROJECT`, `APIGEE_HOST`, and `APIGEE_ENV`. Click <walkthrough-editor-open-file filePath="cors/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

4. Source `env.sh`:

```bash
source ./env.sh
```

## Deploy Apigee components

Deploy `sample-cors` and run the CLI smoke tests:

```bash
./deploy-cors.sh
```

---

## Test CORS Proxy

You can re-run the CLI smoke tests at any time:

```bash
./test/smoke.sh
```

Or test both endpoints manually with `curl`:

```bash
curl -i -H "Origin: https://test-cors.org" "https://$APIGEE_HOST/v1/samples/cors/nocors"
curl -i -H "Origin: https://test-cors.org" "https://$APIGEE_HOST/v1/samples/cors/enabled"
curl -i -X OPTIONS \
  -H "Origin: https://test-cors.org" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: foo" \
  "https://$APIGEE_HOST/v1/samples/cors/enabled"
```

---

## Conclusion & Cleanup

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and verified the CORS sample proxy!

<walkthrough-inline-feedback></walkthrough-inline-feedback>

To clean up, source `env.sh` and run:

```bash
./clean-up-cors.sh
```
