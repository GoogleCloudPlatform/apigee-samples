# Client Credentials Grant Type with OAuth2 Scopes

This sample demonstrates issuing scoped OAuth 2.0 bearer tokens with the `client_credentials` grant type and enforcing [OAuth 2.0 scopes](https://cloud.google.com/apigee/docs/api-platform/security/oauth/working-scopes) (`read` and `write`) across HTTP methods in Apigee.

The proxy is authored as an Apigee Feature Template (`template.yaml` and `features/oauth-client-credentials-with-scope.yaml`) and deployed with `gcloud` (using `apigeecli` for API Product, Developer, and App CRUD).

## How It Works

* Two API Products are provisioned with different allowed scopes:
  * `oauth-client-credentials-product-with-read-scope`: `read`
  * `oauth-client-credentials-product-with-write-scope`: `read`, `write`
* `POST /v1/samples/oauth-client-credentials-with-scope/token` issues a scoped bearer token (180-second TTL) with `Cache-Control: no-store` and `Pragma: no-cache` headers.
* `GET /v1/samples/oauth-client-credentials-with-scope/resource` accepts tokens with `read` or `write` scope (`OAuth-VerifyAccessToken-Read`).
* `POST /v1/samples/oauth-client-credentials-with-scope/resource` requires `write` scope (`OAuth-VerifyAccessToken-Write`) and rejects read-only tokens with HTTP `403`.

## Screencast

[![Alt text](https://img.youtube.com/vi/kZEaKPQshro/0.jpg)](https://www.youtube.com/watch?v=kZEaKPQshro)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to deploy proxies and create products, developers, and apps in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## (QuickStart) Setup using Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=oauth-client-credentials-with-scope/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `oauth-client-credentials-with-scope`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/oauth-client-credentials-with-scope
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```bash
source ./env.sh
```

3. Deploy the Apigee proxy, both API products, developer, and apps, and run the automated smoke tests:

```bash
./deploy-oauth-client-credentials-with-scope.sh
```

## Testing the Proxy

After exporting the printed `APP_READ_SCOPE_*` and `APP_WRITE_SCOPE_*` variables, re-run the smoke tests:

```bash
./test/smoke.sh
```

Or test manually with `curl`:

```bash
READ_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials-with-scope/token" \
  -u "${APP_READ_SCOPE_CLIENT_ID}:${APP_READ_SCOPE_CLIENT_SECRET}" \
  -d "grant_type=client_credentials&scope=read" | jq -r '.access_token')

# Allowed (200 OK)
curl -i "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials-with-scope/resource" \
  -H "Authorization: Bearer ${READ_TOKEN}"

# Rejected (403 Forbidden: InsufficientScope)
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials-with-scope/resource" \
  -H "Authorization: Bearer ${READ_TOKEN}"
```

## Cleanup

To remove the developer apps, developer, API products, and proxy, source `env.sh` and run:

```bash
./clean-up-oauth-client-credentials-with-scope.sh
```
