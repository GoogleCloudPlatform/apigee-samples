# Data Masking in Apigee via the DLP API

This sample shows how to call Cloud Data Loss Prevention (Sensitive Data Protection) from an Apigee API proxy to mask sensitive data in XML and JSON payloads.

---

## Set up your environment

1. Verify your Google Cloud credentials:

```sh
gcloud auth print-access-token
```

If you are not signed in, run `gcloud auth login`.

2. Navigate to the `data-deidentification` directory:

```sh
cd data-deidentification
```

3. Edit <walkthrough-editor-open-file filePath="data-deidentification/env.sh">env.sh</walkthrough-editor-open-file> to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```sh
source ./env.sh
```

---

## Provision and deploy

Run `./setup-data-deidentification.sh` to enable required APIs (if missing), create the DLP service account and IAM bindings, provision two Cloud DLP de-identification templates, import and deploy the Apigee Feature Template proxy via `gcloud`, and run the automated smoke tests:

```sh
./setup-data-deidentification.sh
```

---

## Test XML and JSON masking

Mask URLs, phone numbers, and emails in XML:

```sh
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-xml" \
  -H "Content-Type: application/xml" -d @example-input.xml
```

Mask only email addresses in XML:

```sh
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-xml?justemail=true" \
  -H "Content-Type: application/xml" -d @example-input.xml
```

Mask URLs, phone numbers, and emails in JSON:

```sh
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-json" \
  -H "Content-Type: application/json" -d @example-input.json
```

Mask only email addresses in JSON:

```sh
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/data-deidentification/mask-json?justemail=true" \
  -H "Content-Type: application/json" -d @example-input.json
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have configured and tested Cloud DLP data de-identification from an Apigee proxy.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove the proxy, IAM bindings, service account, and sample DLP templates, source `env.sh` and run:

```bash
./clean-data-deidentification.sh
```
