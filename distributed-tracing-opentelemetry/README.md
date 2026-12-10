<!-- cspell:ignore apigeecli apikey basepath cloudtrace otel otlp spansemantics tracecapture traceconfig traceparent tracestate tracesWriter -->
# Distributed Tracing with OpenTelemetry and Cloud Trace

This sample demonstrates Apigee distributed tracing using the OpenTelemetry Protocol (`OTLP`) exporter (`OPEN_TELEMETRY_CLOUD_TRACE`) and OpenTelemetry span semantics (`OTEL`). It configures a conservative environment-wide sampling baseline, overrides sampling for a single API proxy, propagates W3C Trace Context headers (`traceparent`, `tracestate`, and `baggage`) to the upstream service, and enriches Cloud Trace spans with custom request and response attributes using the `TraceCapture` policy.

Works on Apigee X and Apigee Hybrid 1.15+ (OTLP exporter and OTEL span semantics).

## What this sample demonstrates

- **Environment-level OTLP tracing (`traceConfig`):** Exports traces to Cloud Trace using `exporter: OPEN_TELEMETRY_CLOUD_TRACE`, `traceProtocol: OTLP`, and `spanSemantics: OTEL` with a 5% probability baseline.
- **Per-proxy sampling overrides (`traceConfig/overrides`):** Elevates sampling for `distributed-tracing-opentelemetry` (50% by default) without increasing trace volume across unrelated proxies in the same environment.
- **W3C Trace Context propagation:** Accepts inbound `traceparent`, `tracestate`, and `baggage` headers, emits child spans under the caller's trace ID, and forwards the updated `traceparent` header to the target backend while stripping client credentials (`x-apikey`).
- **Custom span attributes (`TraceCapture`):** Attaches six business and operational metadata attributes (`sample.app_name`, `sample.service_tier`, `sample.correlation_id`, `sample.proxy_basepath`, `sample.target_status`, and `sample.target_host`) directly onto execution spans without writing custom JavaScript or Java. An `AssignMessage` helper (`AM-PrepareResponseTraceVars`) renders numeric response variables such as `response.status.code` into string flow variables first because `TraceCapture` expects string values.
- **End-to-end Cloud Trace verification:** The automated test sends a sampled W3C request, verifies outbound header propagation, and queries the Cloud Trace API to confirm spans and custom attributes landed in Cloud Trace.

## Components

- `template.yaml` and `features/distributed-tracing-opentelemetry.yaml`: Apigee Feature Template proxy on `/v1/samples/distributed-tracing-opentelemetry` enforcing `VerifyAPIKey`, `TraceCapture` (request and response), upstream credential stripping, and sanitized fault responses.
- `env.sh`: Environment variable configuration (`PROJECT`, `APIGEE_HOST`, `APIGEE_ENV`, and optional sampling rate overrides).
- `deploy-distributed-tracing-opentelemetry.sh`: Enables Cloud Trace and Telemetry APIs if needed, imports and deploys the proxy with `gcloud`, configures `traceConfig` and per-proxy `traceConfig/overrides`, provisions the API product, developer, and app, and runs the tests.
- `test/smoke.sh`: Automated tests verifying environment `traceConfig`, per-proxy override, fail-closed auth (`401`), outbound W3C `traceparent` child-span propagation, and Cloud Trace API span ingestion.
- `clean-up-distributed-tracing-opentelemetry.sh`: Idempotent cleanup removing the app, developer, product, per-proxy trace override, environment trace sampling (set `KEEP_ENV_TRACE_CONFIG=true` to keep environment tracing active), and proxy deployment.

## Prerequisites

> **Shared environments:** `deploy-distributed-tracing-opentelemetry.sh` updates the environment-wide `traceConfig` on `$APIGEE_ENV` to use `OPEN_TELEMETRY_CLOUD_TRACE` (`OTLP` + `OTEL`, 5% baseline), and `clean-up-distributed-tracing-opentelemetry.sh` sets environment-wide trace sampling to `OFF` by default. If other proxies in `$APIGEE_ENV` depend on existing trace settings, run this sample in an isolated development environment or pass `KEEP_ENV_TRACE_CONFIG=true` during cleanup.

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) or Apigee Hybrid 1.15+ with external routing configured.
2. Enable the Cloud Trace API (`cloudtrace.googleapis.com`) and Telemetry API (`telemetry.googleapis.com`) in your project (the deploy script enables them automatically if you have permission).
3. Verify your Apigee service agent (`service-<PROJECT_NUMBER>@gcp-sa-apigee.iam.gserviceaccount.com`) has `roles/apigee.serviceAgent` (which includes `cloudtrace.traces.patch` and `telemetry.traces.write`), or grant `roles/telemetry.tracesWriter` and `roles/cloudtrace.agent` for custom runtime service accounts.
4. Make sure `gcloud`, `curl`, and `jq` are available in your `$PATH` (`apigeecli` is installed automatically if missing).

## Quickstart with Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=distributed-tracing-opentelemetry/docs/cloudshell-tutorial.md)

## Deploy and test

Edit `env.sh` with your Apigee project, environment, and hostname, then deploy:

```bash
source ./env.sh
./deploy-distributed-tracing-opentelemetry.sh
```

To re-run the tests independently after deployment:

```bash
source ./env.sh
./test/smoke.sh
```

To send a manual traced request and inspect it in Cloud Trace Explorer:

```bash
export APIKEY="<API_KEY_FROM_DEPLOY_OUTPUT>"
TRACE_ID=$(od -An -tx1 -N16 /dev/urandom | tr -d ' \n')
SPAN_ID=$(od -An -tx1 -N8 /dev/urandom | tr -d ' \n')

curl -i "https://${APIGEE_HOST}/v1/samples/distributed-tracing-opentelemetry/echo" \
  -H "x-apikey: ${APIKEY}" \
  -H "traceparent: 00-${TRACE_ID}-${SPAN_ID}-01" \
  -H "tracestate: apigee-sample=v1" \
  -H "baggage: tenant=acme" \
  -H "x-service-tier: enterprise" \
  -H "x-correlation-id: demo-001"

echo "Inspect trace: https://console.cloud.google.com/traces/explorer;traceId=${TRACE_ID}?project=${PROJECT}"
```

## Cleanup

Remove the deployed resources and disable sample trace sampling:

```bash
source ./env.sh
./clean-up-distributed-tracing-opentelemetry.sh
```

If you share this environment with other traced proxies and want to keep environment-level `traceConfig` active while removing only this sample's override and proxy:

```bash
KEEP_ENV_TRACE_CONFIG=true ./clean-up-distributed-tracing-opentelemetry.sh
```
