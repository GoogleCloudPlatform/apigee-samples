# JSON Web Tokens

<!-- cspell:ignore OAEP -->

---
This sample shows how to generate and verify signed (`RS256`) and encrypted (`RSA-OAEP-256` / `A128GCM`) JWTs using Apigee JWT policies backed by an encrypted environment KVM.

---

## Setup environment

1. Ensure you have an active Google Cloud account selected:

```sh
gcloud auth login
```

2. Navigate to the `json-web-tokens` directory:

```sh
cd json-web-tokens
```

3. Edit <walkthrough-editor-open-file filePath="json-web-tokens/env.sh">env.sh</walkthrough-editor-open-file> to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```sh
source ./env.sh
```

---

## Deploy Apigee components

Run `./deploy-jwt.sh` to generate an ephemeral RSA-2048 keypair, store it in the encrypted `jwt-keys` KVM, import and deploy the Apigee Feature Template proxy via `gcloud`, and run the smoke tests:

```sh
./deploy-jwt.sh
```

### Test the APIs

Generate and verify a signed JWT:

```sh
SIGNED=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/generate-signed" | jq -r '.output_jwt')
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/verify-signed" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "JWT=${SIGNED}"
```

Generate and verify an encrypted JWT:

```sh
ENCRYPTED=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/generate-encrypted" | jq -r '.output_jwt')
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/verify-encrypted" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "JWT=${ENCRYPTED}"
```

---

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and tested signed and encrypted JWT generation and verification in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove the proxy and `jwt-keys` KVM, source `env.sh` and run:

```bash
./clean-up-jwt.sh
```
