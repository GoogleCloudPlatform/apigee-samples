# Deploy Apigee Proxy using Feature Templates (YAML) and Cloud Build

---

This sample demonstrates how to import, deploy, and smoke-test an Apigee Feature Template YAML proxy using `gcloud apigee` and Cloud Build without Maven or `apigeecli`.

---

## Setup environment

1. Ensure you have an active Google Cloud account selected:

```sh
gcloud auth login
```

2. Navigate to the `deploy-apigee-proxy-yaml` directory:

```sh
cd deploy-apigee-proxy-yaml
```

3. Edit <walkthrough-editor-open-file filePath="deploy-apigee-proxy-yaml/env.sh">env.sh</walkthrough-editor-open-file> to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```sh
source ./env.sh
```

---

## Configure Cloud Build IAM

Enable the Cloud Build API and grant `roles/apigee.apiAdminV2` to your Cloud Build service account:

```sh
gcloud services enable cloudbuild.googleapis.com --project="$PROJECT"

gcloud projects add-iam-policy-binding "$PROJECT" \
  --member="serviceAccount:$CLOUD_BUILD_SA" \
  --role="roles/apigee.apiAdminV2"
```

---

## Deploy with Cloud Build

Trigger the pipeline defined in <walkthrough-editor-open-file filePath="deploy-apigee-proxy-yaml/cloudbuild.yaml">cloudbuild.yaml</walkthrough-editor-open-file>:

```sh
./deploy-apigee-proxy-yaml.sh
```

Cloud Build stages the parameterized `template.yaml`, imports a new revision of `sample-hello-cicd-yaml`, deploys it to `$APIGEE_ENV`, waits for `READY` state, and runs `./test/smoke.sh`.

### Test the API

Verify the deployed proxy manually:

```sh
curl -i "https://${APIGEE_HOST}/v1/samples/hello-cicd-yaml"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed an Apigee Feature Template proxy through Cloud Build using `gcloud`.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To undeploy and delete `sample-hello-cicd-yaml`, source `env.sh` and run:

```bash
./clean-up-deploy-apigee-proxy-yaml.sh
```
