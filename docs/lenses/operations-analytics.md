<!-- cspell:ignore apihub llms postClientFlow -->
# Operations & Analytics Lens

Functional references for structured Google Cloud Logging in `PostClientFlow`, streaming SSE logging, shadow traffic mirroring, load balancer exposure, and operational verification.

Agent index for this lens: [`llms-operations-analytics.txt`](../llms-operations-analytics.txt)

## Operational Best Practices

- **Asynchronous logging:** Place `MessageLogging` policies in `PostClientFlow` so logging does not add latency to the client response path. When using AFT YAML, define an explicit `endpoints:` list rather than `defaultEndpoint` so `postClientFlow` is preserved by `gcloud`.
- **Direct Console Trace links:** Modern sample deploy scripts print direct Cloud Console URLs for Apigee Debug (`/debug?project=<PROJECT>`) and Develop (`/develop/<REV>`) so operators can inspect live policy execution immediately.
- **Zero-impact canary testing:** Use the `traffic-mirroring-sharedflow` pattern to shadow production traffic to candidate backends asynchronously without delaying primary responses.

## Active Samples

<!-- BEGIN GENERATED CATALOG: operations-analytics -->
| Sample | Format | Platform | Summary |
| --- | --- | --- | --- |
| [`advanced-api-security-actions-and-risk`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/advanced-api-security-actions-and-risk) | `aft-yaml` | Apigee X & Hybrid | Automates Risk Assessment v2 custom profiles, batchCompute scoring, monitoring conditions, multi-condition IP+ASN Security Actions, and Abuse Detection feedback. |
| [`cloud-logging`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cloud-logging) | `aft-yaml` | Apigee X & Hybrid | Asynchronously writes structured API request logs to Google Cloud Logging using MessageLogging in PostClientFlow. |
| [`exposing-to-internet`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/exposing-to-internet) | `networking` | Apigee X only | Provisions a Google Cloud External Application Load Balancer and managed TLS certificate in front of Apigee X. *(Advanced solution)* |
| [`extension-processor-grpc`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/extension-processor-grpc) | `xml-proxy` | Apigee X only | Integrates Apigee API management with Cloud Load Balancing Service Extensions for gRPC traffic. *(Advanced solution)* |
| [`extension-processor-http`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/extension-processor-http) | `xml-proxy` | Apigee X only | Integrates Apigee API management with Cloud Load Balancing Service Extensions for HTTP traffic. *(Advanced solution)* |
| [`llm-circuit-breaking`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-circuit-breaking) | `aft-yaml` | Apigee X & Hybrid | Protects Vertex AI LLM endpoints with rolling-window quota circuit breaking and automatic secondary-region failover. |
| [`llm-logging`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-logging) | `aft-yaml` | Apigee X & Hybrid | Asynchronously logs structured LLM prompts and candidate responses to Google Cloud Logging via PostClientFlow. |
| [`llm-sse-logging`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-sse-logging) | `aft-yaml` | Apigee X & Hybrid | Captures and logs Server-Sent Events (SSE) LLM token streams asynchronously to Google Cloud Logging. |
| [`llm-token-limits-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-token-limits-v2) | `aft-yaml` | Apigee X & Hybrid | Enforces real-time LLM token consumption limits using API Product LLM quota configurations and native AFT YAML. |
| [`traffic-mirroring-sharedflow`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/traffic-mirroring-sharedflow) | `xml-sharedflow` | Apigee X & Hybrid | Mirrors live API traffic asynchronously to a shadow backend via a reusable Shared Flow without impacting client latency. |
<!-- END GENERATED CATALOG: operations-analytics -->
