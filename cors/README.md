# CORS Security

This sample deploys an Apigee API proxy (`sample-cors`) demonstrating Cross-Origin Resource Sharing (CORS) using Apigee's [CORS policy](https://cloud.google.com/apigee/docs/api-platform/reference/policies/cors-policy). It exposes two loopback proxy endpoints so you can compare behavior side by side:

- `/v1/samples/cors/enabled`: attaches `CORS-AddCORS` in `PreFlow` (supports simple cross-origin requests and `OPTIONS` preflight requests with custom header `foo`)
- `/v1/samples/cors/nocors`: omits the CORS policy as a baseline

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/cors.yaml`) and deployed directly with `gcloud` (no `apigeecli` or Node.js dependencies required).

## Screencast

[![CORS Security Screencast](https://img.youtube.com/vi/8T8dEuUP79w/0.jpg)](https://www.youtube.com/watch?v=8T8dEuUP79w)

## Components

- `template.yaml`: Proxy template for `sample-cors` composing `features/cors.yaml`
- `features/cors.yaml`: Feature defining the `enabled` and `nocors` loopback endpoints, `CORS-AddCORS`, fresh loopback response construction (`AM-BuildResponse` with `createNew="true"` so inbound request headers are not echoed), and sanitized `DefaultFaultRule` handling (`AM-HandleFault`)
- `deploy-cors.sh`: Pure `gcloud` deployment script that imports, deploys, waits for `READY`, and runs `test/smoke.sh`
- `test/smoke.sh`: Zero-dependency `curl` smoke test verifying `nocors`, simple cross-origin `GET` on `enabled`, `OPTIONS` preflight on `enabled`, and loopback header isolation
- `clean-up-cors.sh`: Pure `gcloud` idempotent cleanup script

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Access to deploy proxies in Apigee
4. `gcloud` (with `gcloud apigee apis import --from-template`) and `curl` available on `$PATH` (Cloud Shell includes these)

## QuickStart (Cloud Shell)

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=cors/docs/cloudshell-tutorial.md)

## Setup instructions

1. Clone the repository and enter `cors`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/cors
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_HOST`, and `APIGEE_ENV`, then source it:

```bash
source ./env.sh
```

3. Deploy the proxy and run smoke tests:

```bash
./deploy-cors.sh
```

## Testing

To re-run the CLI smoke tests without redeploying:

```bash
./test/smoke.sh
```

To test CORS preflight manually with `curl`:

```bash
curl -i -X OPTIONS \
  -H "Origin: https://test-cors.org" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: foo" \
  "https://$APIGEE_HOST/v1/samples/cors/enabled"
```

Note: In production, restrict `AllowOrigins` to an explicit origin allowlist rather than reflecting `{request.header.origin}`.

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-cors.sh
```
