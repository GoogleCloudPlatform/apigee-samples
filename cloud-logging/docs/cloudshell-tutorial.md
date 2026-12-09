# Apigee Cloud Logging Tutorial

---
This sample configures an Apigee API proxy that writes structured JSON entries asynchronously to Google Cloud Logging in `PostClientFlow`, deployed from an Apigee Feature Template using `gcloud`.

Let's get started!

---

## Setup environment

Ensure you have an active GCP account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `cloud-logging` directory:

```sh
cd cloud-logging
```

Edit `env.sh` to configure `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`.

Click <walkthrough-editor-open-file filePath="cloud-logging/env.sh">here</walkthrough-editor-open-file> to open the file in the editor.

Source `env.sh`:

```sh
source ./env.sh
```

---

## Check your role and required services

Check the roles granted to your account:

```bash
./check-role.sh
```

Check whether `logging.googleapis.com` is enabled on your project:

```bash
./check-required-services.sh
```

---

## Deploy Apigee components

Create the service account with `roles/logging.logWriter`, import and deploy `sample-cloud-logging` from `template.yaml`, and run the smoke tests:

```sh
./deploy-cloud-logging.sh
```

The proxy writes structured JSON log entries to `projects/$PROJECT/logs/apigee`.

## Test the API and Logging

Send a request to the deployed proxy:

```sh
curl -i "https://$APIGEE_HOST/v1/samples/cloud-logging"
```

Verify the log entry in Cloud Logging:

```sh
gcloud logging read "logName=projects/$PROJECT/logs/apigee" --project="$PROJECT" --limit=5
```

Feel free to explore the entries in the GCP Console under Logging -> Logs Explorer. If you modify `features/cloud-logging.yaml`, run `./redeploy-bundle.sh` to import and deploy a new revision reusing the same service account.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

Congratulations! You have configured an Apigee proxy to write structured log entries asynchronously to Google Cloud Logging.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove the proxy, IAM bindings, and sample service account, source `env.sh` and run:

```bash
./clean-up-cloud-logging.sh
```
