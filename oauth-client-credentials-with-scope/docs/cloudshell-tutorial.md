# Client Credentials Grant Type with Scope

---
This sample demonstrates OAuth 2.0 `client_credentials` token issuance and scope enforcement (`read` and `write`) in Apigee.

---

## Setup environment

1. Ensure you have an active Google Cloud account selected:

```sh
gcloud auth login
```

2. Navigate to the `oauth-client-credentials-with-scope` directory:

```sh
cd oauth-client-credentials-with-scope
```

3. Edit <walkthrough-editor-open-file filePath="oauth-client-credentials-with-scope/env.sh">env.sh</walkthrough-editor-open-file> to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Run the deploy script to import and deploy the Apigee Feature Template proxy via `gcloud`, provision the `read` and `write` API Products, Developer, and Developer Apps, and run the smoke tests:

```sh
./deploy-oauth-client-credentials-with-scope.sh
```

### Test the APIs

Use the printed client credentials to mint a `read`-scoped token (succeeds on `GET /resource`, fails with `403` on `POST /resource`) and a `write`-scoped token (succeeds on both `GET` and `POST /resource`), or re-run `./test/smoke.sh`.

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and tested OAuth 2.0 scope enforcement with the client credentials grant type.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove all provisioned artifacts, source `env.sh` and run:

```bash
./clean-up-oauth-client-credentials-with-scope.sh
```
