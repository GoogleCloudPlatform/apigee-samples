# Threat Protection

---
This sample shows how to implement threat protection using Apigee's [RegularExpressionProtection](https://cloud.google.com/apigee/docs/api-platform/reference/policies/regular-expression-protection) and [JSONThreatProtection](https://cloud.google.com/apigee/docs/api-platform/reference/policies/json-threat-protection-policy) policies, deployed from an Apigee Feature Template using `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `threat-protection` directory in Cloud Shell:

```sh
cd threat-protection
```

Edit the provided sample `env.sh` file, and set the environment variables there.

Click <walkthrough-editor-open-file filePath="threat-protection/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then source `env.sh` in Cloud Shell:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Next, import and deploy the `threat-protection` API proxy and run the automated smoke tests:

```sh
./deploy-threat-protection.sh
```

### Test the API

Run the following command to test `RegularExpressionProtection`:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/threat-protection/json?query=delete"
```

Observe how the API proxy returns `400 Bad Request` with a sanitized JSON error because it detected the `delete` keyword in the query string.

Next, repeat the command with `select` in the query string:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/threat-protection/json?query=select"
```

Observe how the API proxy returns `200 OK` because no threat pattern matched.

Next, verify that a non-JSON `Content-Type` header cannot bypass `JSONThreatProtection`:

```sh
curl -i -X POST "https://$APIGEE_HOST/v1/samples/threat-protection/echo" \
  -H 'Content-Type: text/plain' \
  -d '{"field1":"test_value1","field2":"test_value2","field3":"test_value3","field4":"test_value4","field5":"test_value5","field6":"test_value6"}'
```

Observe how the API proxy returns `415 Unsupported Media Type`.

Now test `JSONThreatProtection` with 6 JSON object entries (exceeding the limit of 5):

```sh
curl -i -X POST "https://$APIGEE_HOST/v1/samples/threat-protection/echo" \
  -H 'Content-Type: application/json' \
  -d '{"field1":"test_value1","field2":"test_value2","field3":"test_value3","field4":"test_value4","field5":"test_value5","field6":"test_value6"}'
```

Observe how the API proxy returns `400 Bad Request` because the payload exceeds `ObjectEntryCount`.

Finally, send a valid JSON payload with 5 object entries:

```sh
curl -i -X POST "https://$APIGEE_HOST/v1/samples/threat-protection/echo" \
  -H 'Content-Type: application/json' \
  -d '{"field1":"test_value1","field2":"test_value2","field3":"test_value3","field4":"test_value4","field5":"test_value5"}'
```

Observe how the API proxy returns `200 OK` along with the echoed request payload.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have implemented threat protection in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To clean up the proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up-threat-protection.sh
```
