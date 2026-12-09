# API Product Operations

This sample shows how to use API Product Operations to control which HTTP verb and path combinations are permitted for an authenticated caller application using API keys or OAuth 2.0 access tokens.

---

## Set up your environment

1. Verify your Google Cloud credentials:

```sh
gcloud auth print-access-token
```

If you are not signed in, run:

```sh
gcloud auth login
```

2. Navigate to the `apiproduct-operations` directory:

```sh
cd apiproduct-operations
```

3. Edit <walkthrough-editor-open-file filePath="apiproduct-operations/env.sh">env.sh</walkthrough-editor-open-file> to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Run the setup script to import and deploy both Apigee Feature Template proxies via `gcloud`, create the developer, three API Products (`viewer`, `creator`, `admin`), and three Developer Apps, and execute the smoke test suite:

```sh
./setup-apiproduct-operations.sh
```

---

## Test with API Keys

Export the `VIEWER_CLIENT_ID`, `CREATOR_CLIENT_ID`, and `ADMIN_CLIENT_ID` variables printed by the setup script, then try:

```sh
# Viewer can list users (200 OK)
curl -i -X GET "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/apikey/users" \
  -H "APIKEY:${VIEWER_CLIENT_ID}"

# Creator cannot list users (401 Unauthorized)
curl -i -X GET "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/apikey/users" \
  -H "APIKEY:${CREATOR_CLIENT_ID}"

# Creator can create users (200 OK)
curl -i -X POST -d '' "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/apikey/users" \
  -H "APIKEY:${CREATOR_CLIENT_ID}"

# Admin can delete users (200 OK)
curl -i -X DELETE "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/apikey/users/1234" \
  -H "APIKEY:${ADMIN_CLIENT_ID}"
```

---

## Test with OAuth 2.0 Access Tokens

Export the matching `*_CLIENT_SECRET` variables, mint a token, and invoke the `/token/users` endpoint:

```sh
VIEWER_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/apiproduct-operations-oauth2-cc/token" \
  -u "${VIEWER_CLIENT_ID}:${VIEWER_CLIENT_SECRET}" \
  -d "grant_type=client_credentials" | jq -r '.access_token')

# Allowed (200 OK)
curl -i -X GET "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/token/users" \
  -H "TOKEN:${VIEWER_TOKEN}"

# Rejected (401 Unauthorized)
curl -i -X POST -d '' "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/token/users" \
  -H "TOKEN:${VIEWER_TOKEN}"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and tested API Product Operation authorization with both API keys and OAuth 2.0 tokens.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove all provisioned Apigee artifacts, source `env.sh` and run:

```bash
./clean-apiproduct-operations.sh
```
