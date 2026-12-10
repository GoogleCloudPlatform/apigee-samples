<!-- cspell:ignore apihub postClientFlow -->
# Operations & Analytics

Decision guide and operational patterns for asynchronous Google Cloud Logging in `PostClientFlow`, streaming SSE token logging, shadow traffic mirroring, external load balancer exposure, and Advanced API Security continuous monitoring conditions.

## Choosing the Right Operational Pattern

| Operational Goal | Recommended Approach | Starting Sample |
| :--- | :--- | :--- |
| **Zero-latency request/response logging** | `MessageLogging` attached in `PostClientFlow` | [`cloud-logging`](../samples/cloud-logging.md), [`llm-logging`](../samples/llm-logging.md) |
| **Streaming LLM telemetry** | `EventFlow` + asynchronous Cloud Logging | [`llm-sse-logging`](../samples/llm-sse-logging.md) |
| **Low-risk shadow canary validation** | Asynchronous Shared Flow traffic mirroring | [`traffic-mirroring-sharedflow`](../samples/traffic-mirroring-sharedflow.md) |
| **Continuous security posture monitoring** | Risk Assessment v2 + `securityMonitoringConditions` | [`advanced-api-security-actions-and-risk`](../samples/advanced-api-security-actions-and-risk.md) |
| **External ingress & Load Balancer extensions** | External HTTPS LB + Cloud LB Service Extensions | [`exposing-to-internet`](../samples/exposing-to-internet.md), [`extension-processor-http`](../samples/extension-processor-http.md), [`extension-processor-grpc`](../samples/extension-processor-grpc.md) |

## Operational Guidelines

- **Asynchronous telemetry (`PostClientFlow`):** Attach `MessageLogging` policies in `PostClientFlow` so logging executes after the response returns to the client without adding request latency. In AFT YAML, define an explicit `endpoints:` list when configuring `postClientFlow`.
- **Live trace verification:** Sample deployment scripts print direct links to the Apigee Debug and Develop views in Google Cloud Console so you can inspect policy execution and flow variables immediately.
- **Clean-slate lifecycle:** Every runnable sample includes an idempotent cleanup script so experiments never leave stray proxies, products, or monitoring conditions behind.

<!-- BEGIN TRACK CTA: operations-analytics -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 10 Operations and Analytics samples</strong>
    <p>Filter by policy name, authoring format, or Apigee X and Apigee Hybrid support in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=operations-analytics">Open Operations and Analytics in Sample Explorer</a>
</div>
<!-- END TRACK CTA: operations-analytics -->
