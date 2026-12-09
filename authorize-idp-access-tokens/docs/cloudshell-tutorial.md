# Authorize IdP Access Tokens

---
This sample validates OIDC JWT access tokens and authorizes the calling client application in Apigee using a reusable Apigee Feature Template feature (`features/authorize-idp-access-tokens.yaml`).

---

## Setup environment

1. Ensure you have an active Google Cloud account selected:

```sh
gcloud auth login
```

2. Navigate to the `authorize-idp-access-tokens` directory:

```sh
cd authorize-idp-access-tokens
```

3. Edit <walkthrough-editor-open-file filePath="authorize-idp-access-tokens/env.sh">env.sh</walkthrough-editor-open-file> to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST` (leave optional IdP variables commented out to use the built-in mock OIDC server), then source it:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Run `./deploy-authorize-idp-access-tokens.sh` to import and deploy the Apigee Feature Template proxies via `gcloud`, provision the API Product, Developer, Developer App, environment property sets, and encrypted mock signing KVM, and run the end-to-end OIDC smoke test:

```sh
./deploy-authorize-idp-access-tokens.sh
```

### Test with Google OAuth Playground or curl

In mock OIDC mode, follow the printed Google OAuth Playground link to step through the authorization code flow interactively (scopes `READ`, `WRITE`, `ACTION`), or call the proxy with any valid JWT access token from your configured IdP:

```bash
curl -i "https://${APIGEE_HOST}/v1/samples/authorize-idp-access-tokens" \
  -H "Authorization: Bearer ${IDP_TOKEN}"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and tested OIDC JWT access token authorization in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove all provisioned artifacts, source `env.sh` and run:

```bash
./clean-up-authorize-idp-access-tokens.sh
```
