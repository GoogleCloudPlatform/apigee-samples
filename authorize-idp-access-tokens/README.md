# Authorize IdP Access Tokens

This sample demonstrates authorizing JWT access tokens (RFC 9068) minted by an OpenID Connect (OIDC) Identity Provider inside Apigee, verifying the token signature via JWKS and mapping the client identifier claim to an Apigee Developer App and API Product.

Instead of deploying a separate Shared Flow and `FlowCallout`, the reusable authorization logic is authored as an Apigee Feature Template feature (`features/authorize-idp-access-tokens.yaml`) parameterized by `TokenClientIdClaim` and composed directly into `sample-authorize-idp-access-tokens` (`template.yaml`). An optional mock OIDC authorization server (`mock-tools/template.yaml`) is also authored as an Apigee Feature Template for turnkey testing.

## Components

* `template.yaml` and `features/authorize-idp-access-tokens.yaml`: `sample-authorize-idp-access-tokens` proxy enforcing `VerifyJWT` (hardcoded `RS256`, JWKS URI, issuer, audience from `idp_configuration` environment property set) followed by `VerifyAPIKey` on `jwt.JWT-VerifyIdPToken.claim.{TokenClientIdClaim}`, forwarding authorized traffic over strict TLS to `https://mocktarget.apigee.net/json`.
* `mock-tools/template.yaml` and `mock-tools/features/authorization-server-mock.yaml`: Mock OIDC server (`/v1/samples/oidc`) storing its RSA signing private key in an encrypted environment KVM (`mock-oidc-keys`) and publishing only the public JWKS in `mock_configuration`.
* `deploy-authorize-idp-access-tokens.sh`, `clean-up-authorize-idp-access-tokens.sh`, and `test/smoke.sh`: `gcloud`-driven proxy deployment with `apigeecli` for API Product, Developer, App, KVM, and environment property set CRUD.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to deploy proxies and create products, developers, apps, KVMs, and environment property sets in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`
   * `openssl`
   * `python3`

## (QuickStart) Setup using Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=authorize-idp-access-tokens/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `authorize-idp-access-tokens`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/authorize-idp-access-tokens
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`. Leave the optional OIDC variables commented out to deploy the built-in mock OIDC server, or set all six optional variables (`JWKS_URI`, `TOKEN_ISSUER`, `TOKEN_AUDIENCE`, `TOKEN_CLIENT_ID_CLAIM`, `IDP_APP_CLIENT_ID`, `IDP_APP_CLIENT_SECRET`) to integrate your own OIDC Identity Provider. Then source `env.sh`:

```bash
source ./env.sh
```

3. Deploy the Apigee artifacts and (in mock mode) run the automated end-to-end OIDC smoke test:

```bash
./deploy-authorize-idp-access-tokens.sh
```

## Testing

In mock OIDC mode, `./deploy-authorize-idp-access-tokens.sh` automatically runs `./test/smoke.sh` (verifying JWKS discovery, unauthorized 401 rejection, `/login` authorization code issuance, `/token` JWT minting, and authorized proxy verification) and prints a preconfigured Google OAuth Playground link.

When using your own OIDC Identity Provider, send a JWT access token to the sample proxy:

```bash
curl -i "https://${APIGEE_HOST}/v1/samples/authorize-idp-access-tokens" \
  -H "Authorization: Bearer ${IDP_TOKEN}"
```

## Cleanup

To remove the developer app, developer, API product, proxies, environment property sets, and mock KVM, source `env.sh` and run:

```bash
./clean-up-authorize-idp-access-tokens.sh
```
