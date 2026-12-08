# Composite API

---
This sample shows how to implement a composite API (mashup) using Apigee's [ServiceCallout](https://cloud.google.com/apigee/docs/api-platform/reference/policies/service-callout-policy) and [ExtractVariables](https://cloud.google.com/apigee/docs/api-platform/reference/policies/extract-variables-policy) policies, deployed from an Apigee Feature Template using `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `composite-api` directory in Cloud Shell:

```sh
cd composite-api
```

Edit the provided sample `env.sh` file, and set the environment variables there.

Click <walkthrough-editor-open-file filePath="composite-api/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Then source `env.sh` in Cloud Shell:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Next, import and deploy the `composite-api` proxy and run the automated smoke tests:

```sh
./deploy-composite-api.sh
```

This script deploys a proxy that calls two APIs in one request flow: first geocoding a city name into latitude and longitude, then fetching the current temperature for those coordinates.

### Test the API

Run the following command to test the composite API:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/composite-api/temperature?near=Chicago"
```

Observe how the API proxy returns `200 OK` along with a JSON response containing the current temperature in Chicago. Open the Apigee Debug tool to trace `SC-Geocode`, `EV-Geocode`, and `AM-Target` in order. Try different cities, or omit `near` to observe the `400 Bad Request` validation response.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have implemented a composite API in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To clean up the proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up-composite-api.sh
```
