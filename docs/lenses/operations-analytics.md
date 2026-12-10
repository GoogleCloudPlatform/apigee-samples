<!-- cspell:ignore apihub postClientFlow -->
# Operations & Analytics

Examples for asynchronous Google Cloud Logging in `PostClientFlow`, streaming SSE token logging, shadow traffic mirroring, external load balancer exposure, and Advanced API Security continuous monitoring conditions.

## Operational Patterns

- **Asynchronous telemetry (`PostClientFlow`):** Attach `MessageLogging` policies in `PostClientFlow` so logging executes after the response returns to the client without adding request latency. In AFT YAML, define an explicit `endpoints:` list when configuring `postClientFlow`.
- **Live trace verification:** Sample deployment scripts print direct links to the Apigee Debug and Develop views in Google Cloud Console so you can inspect policy execution and flow variables immediately.
- **Low-risk canary validation:** Use the [`traffic-mirroring-sharedflow`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/traffic-mirroring-sharedflow) Shared Flow to asynchronously mirror live requests to a shadow backend without impacting primary response times.
- **Continuous security posture monitoring:** Pair Risk Assessment v2 profiles with `securityMonitoringConditions` in [`advanced-api-security-actions-and-risk`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/advanced-api-security-actions-and-risk) to stream proxy posture scores into Cloud Monitoring.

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
