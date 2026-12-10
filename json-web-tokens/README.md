# JSON Web Tokens

<!-- cspell:ignore OAEP -->

This sample demonstrates generating and verifying digitally signed (`RS256`) and encrypted (`RSA-OAEP-256` / `A128GCM`) JSON Web Tokens using Apigee's [JWT policies](https://cloud.google.com/apigee/docs/api-platform/reference/policies/jwt-policies-overview).

The proxy is authored as an Apigee Feature Template (`template.yaml` and `features/json-web-tokens.yaml`) and deployed with `gcloud` (using `apigeecli` for encrypted environment KVM provisioning).

## Endpoints

* `POST /v1/samples/json-web-tokens/generate-signed`: Signs a JWT (`RS256`) using `private.rsa_privatekey` from the encrypted `jwt-keys` environment KVM and returns `output_jwt` with `Cache-Control: no-store`.
* `POST /v1/samples/json-web-tokens/verify-signed`: Verifies a signed JWT passed in form parameter `JWT` against `rsa_publickey`, enforcing hardcoded `RS256`, issuer (`urn://apigee`), subject, audience, and a 30-second `TimeAllowance`.
* `POST /v1/samples/json-web-tokens/generate-encrypted`: Encrypts a JWT (`RSA-OAEP-256` / `A128GCM`) using `rsa_publickey`.
* `POST /v1/samples/json-web-tokens/verify-encrypted`: Decrypts and verifies an encrypted JWT passed in form parameter `JWT` using `private.rsa_privatekey`, enforcing hardcoded key/content algorithms, issuer, subject, and audience.
* `GET /v1/samples/json-web-tokens/public-key`: Returns the PEM-encoded public key. The RSA private key stays strictly inside the encrypted KVM and `private.*` variables and is never exposed over HTTP.

## Screencast

[![Generate and Verify JSON Web Tokens (JWT) video walkthrough](https://img.youtube.com/vi/L0egsQ_AtU4/0.jpg)](https://www.youtube.com/watch?v=L0egsQ_AtU4)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to deploy proxies and manage KVMs in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`
   * `openssl`

## Quickstart with Cloud Shell
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=json-web-tokens/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `json-web-tokens`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/json-web-tokens
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```bash
source ./env.sh
```

3. Generate the RSA-2048 keypair in a temporary directory, populate the encrypted `jwt-keys` KVM, deploy the proxy, and run the automated smoke tests:

```bash
./deploy-jwt.sh
```

## Testing the JWT Proxy

Re-run the automated smoke tests:

```bash
./test/smoke.sh
```

Or test manually with `curl`:

```bash
# Generate and verify a signed JWT
SIGNED=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/generate-signed" | jq -r '.output_jwt')
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/verify-signed" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "JWT=${SIGNED}"

# Generate and verify an encrypted JWT
ENCRYPTED=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/generate-encrypted" | jq -r '.output_jwt')
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/json-web-tokens/verify-encrypted" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "JWT=${ENCRYPTED}"
```

## Cleanup

To remove the `json-web-tokens` proxy and `jwt-keys` KVM, source `env.sh` and run:

```bash
./clean-up-jwt.sh
```
