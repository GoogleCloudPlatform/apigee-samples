# Client Credentials Grant Type

This sample demonstrates the OAuth 2.0 `client_credentials` grant type in Apigee: issuing a short-lived opaque bearer token on `POST /token` and verifying it on `GET /resource`.

The proxy is authored as an Apigee Feature Template (`template.yaml` and `features/oauth-client-credentials.yaml`) and deployed with `gcloud` (using `apigeecli` for API Product, Developer, and App CRUD).

## How It Works

* `POST /v1/samples/oauth-client-credentials/token` validates Basic Auth client credentials and issues an opaque access token (180-second TTL) using `OAuthV2` (`GenerateAccessToken`, RFC 6749 compliant) with `Cache-Control: no-store` and `Pragma: no-cache` headers.
* `GET /v1/samples/oauth-client-credentials/resource` validates the `Authorization: Bearer <token>` header using `OAuthV2` (`VerifyAccessToken`) and builds a clean loopback JSON response (`createNew="true"`).
* Unrecognized paths or methods are rejected with HTTP `404`.

## Screencast

[![Alt text](https://img.youtube.com/vi/8DWRIPuJxvk/0.jpg)](https://www.youtube.com/watch?v=8DWRIPuJxvk)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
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

3. Deploy the Apigee proxy, API product, developer, and app, and run the automated smoke tests:

```bash
./deploy-oauth-client-credentials.sh
```

## Testing the Proxy

After exporting `APP_CLIENT_ID` and `APP_CLIENT_SECRET` from the deploy script output, re-run the smoke tests:

```bash
./test/smoke.sh
```

Or send requests manually:

```bash
# Obtain a short-lived opaque access token
ACCESS_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/token" \
  -u "${APP_CLIENT_ID}:${APP_CLIENT_SECRET}" \
  -d "grant_type=client_credentials" | jq -r '.access_token')

# Access the protected resource
curl -i "https://${APIGEE_HOST}/v1/samples/oauth-client-credentials/resource" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}"
```

## Cleanup

To remove the developer app, developer, API product, and proxy, source `env.sh` and run:

```bash
./clean-up-oauth-client-credentials.sh
```
