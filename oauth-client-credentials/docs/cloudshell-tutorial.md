# Client Credentials Grant Type and OAuth 2.0 Scopes

---
This sample demonstrates issuing and verifying OAuth 2.0 opaque bearer tokens using the `client_credentials` grant type and enforcing `read`/`write` scopes across HTTP methods in Apigee.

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

Run the deploy script to import and deploy the Apigee Feature Template proxy via `gcloud`, create the read and write API Products, Developer, and Developer Apps, and execute the smoke tests:

```sh
./deploy-oauth-client-credentials.sh
```

### Test the APIs

Obtain a read-scoped opaque access token using the printed read-scope app credentials:

```bash
READ_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/token" \
  -u "${APP_READ_SCOPE_CLIENT_ID}:${APP_READ_SCOPE_CLIENT_SECRET}" \
  -d "grant_type=client_credentials&scope=read" | jq -r '.access_token')
```

Verify `GET /resource` succeeds (`200 OK`) and `POST /resource` is rejected (`403 InsufficientScope`):

```bash
curl -i "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/resource" \
  -H "Authorization: Bearer ${READ_TOKEN}"

curl -i -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/resource" \
  -H "Authorization: Bearer ${READ_TOKEN}"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and tested the OAuth 2.0 client credentials and scope enforcement flow in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove all provisioned artifacts, source `env.sh` and run:

```bash
./clean-up-oauth-client-credentials.sh
```
