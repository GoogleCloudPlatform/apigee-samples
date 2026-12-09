# Manual Steps for Cloud Functions Sample

## Verify Authentication

```sh
gcloud auth login
```

## Set Up the Environment

Navigate to `cloud-functions`, edit `env.sh` (your Apigee project and Cloud Functions project may be the same or different), and source it:

```sh
cd cloud-functions
source ./env.sh
gcloud config set project "$APIGEE_PROJECT"
```

## Enable APIs

```sh
gcloud services enable \
  artifactregistry.googleapis.com \
  iam.googleapis.com \
  cloudfunctions.googleapis.com \
  run.googleapis.com \
  cloudbuild.googleapis.com \
  logging.googleapis.com \
  --project="$CLOUD_FUNCTIONS_PROJECT"
```

## Create Service Accounts

```sh
CF_SA_NAME=cf-apigee-sample-sa-1
gcloud iam service-accounts create "$CF_SA_NAME" --project "$CLOUD_FUNCTIONS_PROJECT"
CF_SA_EMAIL="${CF_SA_NAME}@${CLOUD_FUNCTIONS_PROJECT}.iam.gserviceaccount.com"

PROXY_SA_NAME=proxy-apigee-sample-sa-1
gcloud iam service-accounts create "$PROXY_SA_NAME" --project "$APIGEE_PROJECT"
PROXY_SA_EMAIL="${PROXY_SA_NAME}@${APIGEE_PROJECT}.iam.gserviceaccount.com"
```

## Deploy the Private Cloud Function (2nd Gen)

Inspect [app/app.js](./app/app.js), then deploy with `--no-allow-unauthenticated`:

```sh
gcloud functions deploy "$CLOUD_FUNCTION_NAME" \
  --gen2 \
  --project="$CLOUD_FUNCTIONS_PROJECT" \
  --runtime=nodejs22 \
  --region="$CLOUD_FUNCTIONS_REGION" \
  --source=./app \
  --no-allow-unauthenticated \
  --service-account="$CF_SA_EMAIL" \
  --entry-point=hello-sample \
  --trigger-http
```

Resolve the Cloud Function URL and confirm unauthenticated requests are rejected with `403`:

```sh
CF_URL=$(gcloud functions describe "$CLOUD_FUNCTION_NAME" \
  --gen2 \
  --region="$CLOUD_FUNCTIONS_REGION" \
  --project="$CLOUD_FUNCTIONS_PROJECT" \
  --format="value(serviceConfig.uri)")
curl -i "${CF_URL}/hello-sample"
```

## Grant Invoker Permission to the Proxy Service Account

```sh
gcloud functions add-invoker-policy-binding "$CLOUD_FUNCTION_NAME" \
  --member="serviceAccount:${PROXY_SA_EMAIL}" \
  --region="$CLOUD_FUNCTIONS_REGION" \
  --project="$CLOUD_FUNCTIONS_PROJECT"
```

## Prepare and Deploy the Apigee Feature Template Proxy

The proxy is defined declaratively in [template.yaml](./template.yaml) and [features/cloud-functions.yaml](./features/cloud-functions.yaml) with `GoogleIDToken` authentication and strict TLS (`SSLInfo` `Enabled: true`, `Enforce: true`).

Validate the resolved Cloud Function URL:

```sh
./prepare-api-proxy.sh
```

Stage the resolved target URL into a temporary template copy, import and deploy with `gcloud beta apigee apis deploy --service-account`, and run the automated smoke tests:

```sh
./import-and-deploy-proxy.sh
```

## Invoke the Apigee Proxy

```sh
curl -i "https://$APIGEE_HOST/v1/samples/cloud-function-http-trigger/hello-sample"
```

You should see `200 OK` with a timestamped `Hello, World!` body and an `apiproxy: cloud-function-http-trigger r...` header. Unknown paths return `404 Not Found` with a structured JSON error.

## Cleanup

```sh
./clean-cloud-functions.sh
```
