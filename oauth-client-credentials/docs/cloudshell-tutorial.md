# Client Credentials Grant Type

---
This sample demonstrates issuing and verifying OAuth 2.0 opaque bearer tokens using the `client_credentials` grant type in Apigee.

---

## Setup environment

1. Ensure you have an active Google Cloud account selected:

```sh
gcloud auth login
```

2. Navigate to the `oauth-client-credentials` directory:

```sh
cd oauth-client-credentials
```

3. Edit <walkthrough-editor-open-file filePath="oauth-client-credentials/env.sh">env.sh</walkthrough-editor-open-file> to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Run the deploy script to import and deploy the Apigee Feature Template proxy via `gcloud`, create the API Product, Developer, and Developer App, and execute the smoke tests:

```sh
./deploy-oauth-client-credentials.sh
```

### Test the APIs

Obtain a short-lived opaque access token using the printed client credentials:

```bash
ACCESS_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/token" \
  -u "${APP_CLIENT_ID}:${APP_CLIENT_SECRET}" \
  -d "grant_type=client_credentials" | jq -r '.access_token')
```

Call the protected resource with the bearer token:

```bash
curl -i "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/resource" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and tested the OAuth 2.0 client credentials flow in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove all provisioned artifacts, source `env.sh` and run:

```bash
./clean-up-oauth-client-credentials.sh
```
