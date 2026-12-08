# Basic Caching

This sample shows how to implement caching using Apigee's [ResponseCache](https://cloud.google.com/apigee/docs/api-platform/reference/policies/response-cache-policy), [PopulateCache](https://cloud.google.com/apigee/docs/api-platform/reference/policies/populate-cache-policy), and [LookupCache](https://cloud.google.com/apigee/docs/api-platform/reference/policies/lookup-cache-policy) policies.

The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/basic-caching.yaml`) and deployed directly with `gcloud` (no `apigeecli` or Node.js dependencies required).

## About caching

Apigee caching policies reduce backend calls and latency by caching backend HTTP responses (`ResponseCache`) and arbitrary runtime values (`PopulateCache` and `LookupCache`). For more details, see [Caching and persistence overview](https://cloud.google.com/apigee/docs/api-platform/cache/persistence-tools) and [Support for HTTP response headers](https://cloud.google.com/apigee/docs/api-platform/cache/http-response-caching).

## Components

- `template.yaml`: Proxy template exposing `/v1/samples/basic-caching` and routing to `https://mocktarget.apigee.net/json` (replacing the unauthenticated Google Books API endpoint that returns HTTP 429 when public quota is exhausted)
- `features/basic-caching.yaml`: Reusable feature providing `ResponseCache` (`RC-CacheVolumes` with `x-bypass-cache: true` override), `PopulateCache` (`PC-SetCachedOnDateTime`), `LookupCache` (`LC-LookupCachedOnDateTime` in `ProxyEndpoint` `PostFlow` on cache hits), `AM-SetCacheHitHeader`, `AM-SetCachedOnHeader`, and sanitized `DefaultFaultRule` handling (`AM-HandleFault`)
- `deploy-basic-caching.sh`: Pure `gcloud` deployment script that imports, deploys, waits for `READY`, and runs `test/smoke.sh`
- `test/smoke.sh`: Zero-dependency `curl` and `jq` smoke test covering cache bypass, cold cache miss, and warm cache hit with `cached-on` header verification
- `clean-up-basic-caching.sh`: Pure `gcloud` idempotent cleanup script

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Access to deploy proxies in Apigee
4. `gcloud` (with `gcloud apigee apis import --from-template`), `curl`, and `jq` available on `$PATH` (Cloud Shell includes these)

## QuickStart (Cloud Shell)

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=basic-caching/docs/cloudshell-tutorial.md)

## Setup instructions

1. Clone the repository and enter `basic-caching`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/basic-caching
```

2. Edit `env.sh` to set `PROJECT`, `APIGEE_HOST`, and `APIGEE_ENV`, then source it:

```bash
source ./env.sh
```

3. Deploy the proxy and run smoke tests:

```bash
./deploy-basic-caching.sh
```

## Testing

To re-run the smoke tests without redeploying:

```bash
./test/smoke.sh
```

To test manually with `curl`:

```bash
curl -i "https://$APIGEE_HOST/v1/samples/basic-caching?q=apigee&country=us"
```

## Cleanup

Source `env.sh` and run:

```bash
source ./env.sh
./clean-up-basic-caching.sh
```
