# API Product Operations

This sample demonstrates how [API Product Operations](https://cloud.google.com/apigee/docs/api-platform/publish/what-api-product) authorize specific HTTP verb and path combinations for calling applications, using either API keys (`VerifyAPIKey`) or OAuth 2.0 access tokens (`OAuthV2/VerifyAccessToken`).

Both sample proxies are authored as Apigee Feature Templates (`proxies/apiproduct-operations/template.yaml` and `proxies/apiproduct-operations-oauth2/template.yaml`) and deployed with `gcloud` (using `apigeecli` for API Product, Developer, and App CRUD).

## Configured API Products

Three API Products are provisioned from the JSON operation configs in `configuration-data/`:

| Product | Allowed Operations |
| ------- | ------------------ |
| `apiproduct-operations-viewer` | `GET /*/users`, `GET /*/users/*` |
| `apiproduct-operations-creator` | `POST /*/users` |
| `apiproduct-operations-admin` | `GET /*/users`, `POST /*/users`, `GET /*/users/*`, `PUT /*/users/*`, `DELETE /*/users/*` |

## Proxies

* `apiproduct-operations` (`/v1/samples/apiproduct-operations`): Loopback proxy enforcing API Product operation rules on `/apikey/users*` (via `VerifyAPIKey`) and `/token/users*` (via `OAuthV2` `VerifyAccessToken`). Loopback responses use `createNew="true"` with `Cache-Control: no-store` and `X-Content-Type-Options: nosniff`.
* `apiproduct-operations-oauth2` (`/v1/samples/apiproduct-operations-oauth2-cc`): Loopback OAuth 2.0 client credentials token issuer (`POST /token`) using pure XML policies (`OAuthV2` with `<GenerateResponse enabled="false"/>` and `AssignMessage` `AM-BuildTokenResponse`) with a fixed 30-minute token TTL and RFC 6749 `Cache-Control: no-store` / `Pragma: no-cache` headers.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to create and deploy proxies, products, developers, and apps in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## (QuickStart) Setup using Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=apiproduct-operations/docs/cloudshell-tutorial.md)

## Manual Setup Instructions

1. Clone the `apigee-samples` repo and switch to `apiproduct-operations`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/apiproduct-operations
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`, then source it:

```bash
source ./env.sh
```

3. Deploy both proxies, provision the three API Products, Developer, and Apps, and run the automated smoke tests:

```bash
./setup-apiproduct-operations.sh
```

## Running the Smoke Tests

After exporting the six credential variables printed by `./setup-apiproduct-operations.sh`, you can re-run the automated smoke test suite directly:

```bash
./test/smoke.sh
```

## Manually Send Requests

Test API key authorization:

```bash
# Allowed (200 OK): viewer can GET /*/users
curl -i -X GET "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/apikey/users" -H "APIKEY:${VIEWER_CLIENT_ID}"

# Rejected (401 Unauthorized): creator cannot GET /*/users
curl -i -X GET "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/apikey/users" -H "APIKEY:${CREATOR_CLIENT_ID}"
```

Test OAuth 2.0 token authorization:

```bash
VIEWER_TOKEN=$(curl -sS -X POST "https://${APIGEE_HOST}/v1/samples/apiproduct-operations-oauth2-cc/token" \
  -u "${VIEWER_CLIENT_ID}:${VIEWER_CLIENT_SECRET}" \
  -d "grant_type=client_credentials" | jq -r '.access_token')

curl -i -X GET "https://${APIGEE_HOST}/v1/samples/apiproduct-operations/token/users" -H "TOKEN:${VIEWER_TOKEN}"
```

## Cleanup

To remove the developer apps, developer, API products, and both proxies, source `env.sh` and run:

```bash
./clean-apiproduct-operations.sh
```
