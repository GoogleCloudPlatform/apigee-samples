# Extract Variables and Assign Message

---
This sample shows how to extract fields from XML and JSON responses using `ExtractVariables`, `XMLToJSON`, and `AssignMessage`, deployed from an Apigee Feature Template using `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `extract-variables` directory in Cloud Shell:

```sh
cd extract-variables
```

Edit the provided sample `env.sh` file, and set the environment variables there.

Click <walkthrough-editor-open-file filePath="extract-variables/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then source `env.sh` in Cloud Shell:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Next, import and deploy the `extract-variables` API proxy and run the automated smoke tests:

```sh
./deploy.sh
```

### Test the API

Run the following `curl` command:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/extract-variables"
```

Use the Apigee Debug tool to trace how the proxy:

1. Extracts `/root/city` and `/root/state` from the XML target response using XPath (`EV-Parse-XML-Fields`).
2. Converts the response payload from XML to JSON (`X2J-XML-to-JSON`).
3. Extracts `$.root.firstName` and `$.root.lastName` from the JSON payload using JSONPath (`EV-Parse-JSON-Fields`).
4. Assigns all four extracted variables to HTTP response headers (`AM-Set-Headers`).

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have implemented a proxy that extracts variables from XML and JSON and assigns custom response headers.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To clean up the proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up.sh
```
