# Client Credentials Grant Type and OAuth 2.0 Scopes

This sample demonstrates the OAuth 2.0 `client_credentials` grant type and [OAuth 2.0 scope enforcement](https://cloud.google.com/apigee/docs/api-platform/security/oauth/working-scopes) (`read` and `write`) in Apigee.

**Compatibility:** Works on Apigee X and Apigee Hybrid.

The proxy is authored as an Apigee Feature Template (`template.yaml` and `features/oauth-client-credentials.yaml`) and deployed with `gcloud` (using `apigeecli` for API Product, Developer, and App CRUD).

## How It Works

* Two API Products are provisioned with different allowed scopes:
  * `oauth-client-credentials-read-product`: `read`
  * `oauth-client-credentials-write-product`: `read`, `write`
* `POST /v1/samples/oauth-client-credentials/token` validates Basic Auth client credentials and issues a short-lived opaque access token (180-second TTL, with optional `scope` parameter) using `OAuthV2` (`GenerateAccessToken`, RFC 6749 compliant) with `Cache-Control: no-store` and `Pragma: no-cache` headers.
* `GET /v1/samples/oauth-client-credentials/resource` accepts tokens with `read` or `write` scope (`OAuth-VerifyAccessToken-Read`) and returns a loopback JSON response (`createNew="true"`).
* `POST /v1/samples/oauth-client-credentials/resource` requires `write` scope (`OAuth-VerifyAccessToken-Write`) and rejects read-only tokens with HTTP `403` (`InsufficientScope`).
* Unrecognized paths or methods are rejected with HTTP `404`.

## Screencasts

* Client credentials flow: [YouTube walkthrough](https://www.youtube.com/watch?v=8DWRIPuJxvk)
* OAuth 2.0 scopes: [YouTube walkthrough](https://www.youtube.com/watch?v=kZEaKPQshro)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) (or Apigee Hybrid)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee instance
3. Permissions to deploy proxies and create products, developers, and apps in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## (QuickStart) Setup using Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=oauth-client-credentials/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `oauth-client-credentials`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/oauth-client-credentials
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```bash
source ./env.sh
```

3. Deploy the Apigee proxy, both API products, developer, and apps, and run the automated smoke tests:

```bash
./deploy-oauth-client-credentials.sh
```

## Testing the Proxy

After exporting the printed `APP_READ_SCOPE_*` and `APP_WRITE_SCOPE_*` variables, re-run the smoke tests:

```bash
./test/smoke.sh
```

Or test manually with `curl`:

```bash
# Obtain a read-scoped access token (scope defaults to the product's allowed scopes if omitted)
READ_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/token" \
  -u "${APP_READ_SCOPE_CLIENT_ID}:${APP_READ_SCOPE_CLIENT_SECRET}" \
  -d "grant_type=client_credentials&scope=read" | jq -r '.access_token')

# Allowed (200 OK)
curl -i "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/resource" \
  -H "Authorization: Bearer ${READ_TOKEN}"

# Rejected (403 Forbidden: InsufficientScope)
curl -i -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/resource" \
  -H "Authorization: Bearer ${READ_TOKEN}"

# Obtain a write-scoped access token and call POST /resource (200 OK)
WRITE_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/token" \
  -u "${APP_WRITE_SCOPE_CLIENT_ID}:${APP_WRITE_SCOPE_CLIENT_SECRET}" \
  -d "grant_type=client_credentials&scope=write" | jq -r '.access_token')

curl -i -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/resource" \
  -H "Authorization: Bearer ${WRITE_TOKEN}"
```

## Cleanup

To remove the developer apps, developer, API products, and proxy, source `env.sh` and run:

```bash
./clean-up-oauth-client-credentials.sh
```
