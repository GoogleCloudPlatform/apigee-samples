# Property Set

---
This sample shows how to define a [Property Set](https://cloud.google.com/apigee/docs/api-platform/cache/property-sets) resource (`myProps.properties`) and read its values using `AssignMessage` and `JavaScript`, deployed from an Apigee Feature Template using `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `property-set` directory in Cloud Shell:

```sh
cd property-set
```

Edit the provided sample `env.sh` file, and set the environment variables there.

Click <walkthrough-editor-open-file filePath="property-set/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then source `env.sh` in Cloud Shell:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Next, import and deploy the `property-set` API proxy and run the automated smoke tests:

```sh
./deploy.sh
```

### Test the API

Run the following `curl` command:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/property-set"
```

Verify that:

1. `AM-SetResponseUsingPropertySet` returns `{"foo":"bar","message":"This is a basic message."}` from `propertyset.myProps.foo` and `propertyset.myProps.message`.
2. `JS-SetHeadersUsingPropertySet` sets `x-baz: biff` and `x-note: This is an important message.` from `propertyset.myProps.baz` and `propertyset.myProps.note_message`.

Note: store sensitive credentials in encrypted Key Value Maps (KVMs), not in property sets.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have implemented a proxy that reads configuration values from a Property Set using `AssignMessage` and `JavaScript`.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To clean up the proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up.sh
```
