<!-- cspell:ignore apihub otel otlp postClientFlow traceparent -->
# Performance & Operations

Decision guide and runtime patterns for low-latency caching, traffic smoothing, streaming protocols (gRPC, WebSockets, SSE), OpenTelemetry distributed tracing to Cloud Trace, asynchronous Google Cloud Logging in `PostClientFlow`, shadow traffic mirroring, external load balancing, and continuous security posture monitoring.

## Choosing the Right Performance & Operational Pattern

| Operational Goal | Recommended Policy / Pattern | Starting Sample |
| :--- | :--- | :--- |
| **Response caching & burst smoothing** | `ResponseCache`, `SpikeArrest`, and API Product quotas | [`basic-caching`](../samples/basic-caching.md), [`spike-arrest`](../samples/spike-arrest.md), [`basic-quota`](../samples/basic-quota.md) |
| **HTTP/2 gRPC & WebSocket passthrough** | Native streaming proxy configuration | [`grpc`](../samples/grpc.md), [`websockets`](../samples/websockets.md) |
| **OpenTelemetry tracing & Cloud Trace** | `OPEN_TELEMETRY_CLOUD_TRACE` (`OTLP` + `OTEL`), per-proxy overrides, `TraceCapture` | [`distributed-tracing-opentelemetry`](../samples/distributed-tracing-opentelemetry.md) |
| **Zero-latency request & LLM logging** | `MessageLogging` attached in `PostClientFlow` | [`cloud-logging`](../samples/cloud-logging.md), [`llm-logging`](../samples/llm-logging.md), [`llm-sse-logging`](../samples/llm-sse-logging.md) |
| **Resilience & shadow canary validation** | Rolling-window circuit breaker + asynchronous Shared Flow mirroring | [`llm-circuit-breaking`](../samples/llm-circuit-breaking.md), [`traffic-mirroring-sharedflow`](../samples/traffic-mirroring-sharedflow.md) |
| **External ingress & Load Balancer extensions** | External HTTPS LB + Cloud LB Service Extensions | [`exposing-to-internet`](../samples/exposing-to-internet.md), [`extension-processor-http`](../samples/extension-processor-http.md), [`extension-processor-grpc`](../samples/extension-processor-grpc.md) |
| **Continuous security posture monitoring** | Risk Assessment v2 + `securityMonitoringConditions` | [`advanced-api-security-actions-and-risk`](../samples/advanced-api-security-actions-and-risk.md) |

## Performance & Reliability Guidelines

- **Favor native policies and MessageTemplates:** Built-in policies and `AssignMessage` `MessageTemplate` functions execute without allocating a Rhino JavaScript context on message processor threads.
- **Keep logging off the critical path (`PostClientFlow` vs. `PostProxyFlowHook`):** Attach `MessageLogging` in `PostClientFlow` so telemetry writes execute after the response returns to the client. In AFT YAML, define an explicit `endpoints:` list when configuring `postClientFlow`. Note that environment-wide `PostProxyFlowHook` Shared Flows run before `PostClientFlow` (on the response path), so reserve `PostProxyFlowHook` for shared response hardening and keep asynchronous Cloud Logging in proxy `PostClientFlow` (or lightweight non-blocking logging).
- **Use per-proxy OTLP trace overrides:** Keep environment-wide `traceConfig` sampling conservative (for example, 5%) and use `traceConfig/overrides` to increase sampling selectively for specific proxies. When capturing numeric or boolean variables with `TraceCapture`, render them into string flow variables via `AssignMessage` first.
- **Preserve streaming paths:** Avoid buffering full request or response bodies in global Flow Hooks when serving SSE, gRPC, or large binary payloads.
- **Validate with live traces:** Deployment scripts print direct links to the Apigee Debug, Develop, and Cloud Trace Explorer views so you can inspect per-step latency and flow variables immediately.

<!-- BEGIN TRACK CTA: performance-operations -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 18 Performance & Operations samples</strong>
    <p>Filter by policy name, authoring format, or platform compatibility in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=performance-operations">Open Performance & Operations in Sample Explorer</a>
</div>
<!-- END TRACK CTA: performance-operations -->
