<!--
 Copyright 2026 Google LLC

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

      http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
-->
<!-- cspell:ignore apigeecli apikey otel otlp tracecapture traceconfig traceparent tracestate -->
# Distributed Tracing with OpenTelemetry and Cloud Trace

---

This tutorial walks through enabling OpenTelemetry (`OTLP`) distributed tracing to Cloud Trace on an Apigee environment, adding a per-proxy sampling override, enriching spans with the `TraceCapture` policy, and verifying end-to-end W3C `traceparent` propagation.

---

## Configure the environment

Ensure your Cloud Shell project is configured and discover your Apigee environment and hostname:

```sh
gcloud config get-value project
gcloud apigee environments list
gcloud apigee envgroups list
```

Change to the `distributed-tracing-opentelemetry` directory:

```sh
cd distributed-tracing-opentelemetry
```

Open `env.sh` and set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`:

Click <walkthrough-editor-open-file filePath="distributed-tracing-opentelemetry/env.sh">here</walkthrough-editor-open-file> to edit `env.sh`.

Source the environment file:

```sh
source ./env.sh
```

---

## Deploy and verify

Deploy the proxy, configure OpenTelemetry tracing and the per-proxy sampling override, provision the API product and app, and run the automated tests:

```sh
./deploy-distributed-tracing-opentelemetry.sh
```

You can also inspect the AFT YAML proxy files directly:

- <walkthrough-editor-open-file filePath="distributed-tracing-opentelemetry/template.yaml">template.yaml</walkthrough-editor-open-file>
- <walkthrough-editor-open-file filePath="distributed-tracing-opentelemetry/features/distributed-tracing-opentelemetry.yaml">features/distributed-tracing-opentelemetry.yaml</walkthrough-editor-open-file>

The test suite verifies the OTLP environment configuration, the per-proxy override, fail-closed auth (`401`), W3C `traceparent` child-span propagation to the backend, and span ingestion with custom `TraceCapture` attributes in Cloud Trace.

---

## Inspect traces

Open the **Cloud Trace Explorer** and **Apigee Debug** links printed by the deploy script to inspect the exported OpenTelemetry spans, W3C `traceparent` parent-child linkage, and custom `TraceCapture` attributes (`sample.app_name`, `sample.service_tier`, `sample.correlation_id`, `sample.proxy_basepath`, `sample.target_status`, and `sample.target_host`).

---

## Summary

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have configured OpenTelemetry distributed tracing with Cloud Trace, per-proxy sampling overrides, W3C context propagation, and custom `TraceCapture` span attributes in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Remove the app, developer, API product, per-proxy trace override, environment sample trace config, and proxy deployment:

```bash
./clean-up-distributed-tracing-opentelemetry.sh
```

> **Shared environments:** By default, cleanup sets environment-level `traceConfig` sampling to `OFF`. If other proxies in this environment rely on OpenTelemetry tracing, preserve the environment trace configuration while removing only this sample's override and proxy:
>
> ```bash
> KEEP_ENV_TRACE_CONFIG=true ./clean-up-distributed-tracing-opentelemetry.sh
> ```
