# Basic Quota

---
This sample shows how to implement dynamic per-app API consumption limits using Apigee's [Quota](https://cloud.google.com/apigee/docs/api-platform/reference/policies/quota-policy) policy, deployed from an Apigee Feature Template using `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `basic-quota` directory:

```sh
cd basic-quota
```

Edit `env.sh` to set `PROJECT`, `APIGEE_HOST`, and `APIGEE_ENV`.

Click <walkthrough-editor-open-file filePath="basic-quota/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Source `env.sh`:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Import and deploy the `basic-quota` proxy, create the two API products (`basic-quota-trial` and `basic-quota-premium`), developer, and apps, and run the smoke tests:

```sh
./deploy-basic-quota.sh
```

### Test the APIs

Export the two app keys printed by the deployment script:

```sh
export CLIENT_ID_1=<trial app key>
export CLIENT_ID_2=<premium app key>
```

Call the proxy repeatedly with the trial key (wait up to one minute after the smoke test resets the counter):

```sh
curl -i -H "x-apikey: $CLIENT_ID_1" "https://$APIGEE_HOST/v1/samples/basic-quota"
```

Observe how `available` and `used` update on each call, and how the 11th request within one minute returns HTTP `429 Too Many Requests`.

Next, call the proxy with the premium key:

```sh
curl -i -H "x-apikey: $CLIENT_ID_2" "https://$APIGEE_HOST/v1/samples/basic-quota"
```

Observe that `allowed` is `1000` (driven dynamically by the `basic-quota-premium` product) and its counter is isolated from the trial app.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have implemented a dynamic per-app API quota limit in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove all artifacts from your Apigee organization, source `env.sh` and run:

```bash
./clean-up-basic-quota.sh
```
