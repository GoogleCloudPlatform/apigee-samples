# Monolith to Microservice Migration based on Paths

This sample demonstrates how Apigee can serve as a [strangler fig](https://martinfowler.com/bliki/StranglerFigApplication.html) facade to incrementally migrate API paths from a legacy monolith to microservices without changing client URLs or redeploying the proxy.

The `custom-routing` proxy is authored as an Apigee Feature Template (`template.yaml` and `features/custom-routing.yaml`) with parameterized HTTPS target URLs (`MicroserviceTargetUrl` and `LegacyTargetUrl`) and deployed with `gcloud` (using `apigeecli` for proxy-scoped KVM provisioning).

## How It Works

1. `CORS-CheckCORS` handles browser preflight requests cleanly with `AllowCredentials=false` and `AllowOrigins=*`.
2. `KVM-GetAllPaths` loads the comma-separated allowlist (`allPaths`) from the proxy-scoped KVM `routing-rules`.
3. `JS-ExtractPath` (`pathMatcher.js`) trims patterns, rejects path traversal (`..`), and matches `proxy.pathsuffix` against exact or `*`-wildcard path patterns to populate `searchKey`.
4. `RF-404` rejects unrecognized paths with HTTP `404`.
5. `KVM-GetBackend` looks up `searchKey` in `routing-rules`. If the value is `microservice`, the `Microservice` route rule forwards to `MicroserviceTargetUrl`; otherwise traffic falls through to `Monolith` (`LegacyTargetUrl`). Both targets enforce TLS (`SSLInfo`) and disable path suffix copying (`target.copy.pathsuffix=false`).

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Permissions to deploy proxies and manage KVMs in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## (QuickStart) Setup using Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=monolith-to-microservices-based-on-paths/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to `monolith-to-microservices-based-on-paths`:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/monolith-to-microservices-based-on-paths
```

2. Edit `env.sh` to set `PROJECT_ID`, `APIGEE_HOST`, `APIGEE_ENV`, `MICROSERVICE_PATH`, and `LEGACY_PATH`, then source it:

```bash
source ./env.sh
```

The default `env.sh` points `MICROSERVICE_PATH` to `https://mocktarget.apigee.net/json` and `LEGACY_PATH` to `https://mocktarget.apigee.net/xml` so you can immediately distinguish microservice (JSON) and monolith (XML) responses.

3. Deploy the `custom-routing` proxy, create and seed the `routing-rules` KVM from `proxy__custom-routing__routing-rules__kvmfile__0.json_sample`, and run the smoke tests:

```bash
./setup.sh
```

## Updating Routing Rules Without Redeploying

To migrate an additional path (for example, `/still/legacy`) to the microservice backend without redeploying the proxy, update the `routing-rules` KVM directly:

```bash
TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
apigeecli kvms entries create -p custom-routing -m routing-rules -k "/still/legacy" -l "microservice" -o "$PROJECT_ID" -t "$TOKEN"
```

## Testing the Routing Proxy

Run the automated smoke test suite:

```bash
./test/smoke.sh
```

Or send requests manually:

```bash
# Unrecognized path -> HTTP 404
curl -i "https://${APIGEE_HOST}/v1/samples/custom-routing/invalid-path"

# Migrated path -> Microservice target
curl -i "https://${APIGEE_HOST}/v1/samples/custom-routing/migrated"

# Unmigrated path -> Monolith target
curl -i "https://${APIGEE_HOST}/v1/samples/custom-routing/still/legacy"
```

## Cleanup

To remove the `routing-rules` KVM and `custom-routing` proxy, source `env.sh` and run:

```bash
./cleanup.sh
```
