<!-- cspell:ignore apihub -->
# Performance & AI

Decision guide and runtime guidelines for low-latency caching, traffic smoothing, streaming protocols (SSE, gRPC, WebSockets), and Apigee AI Gateway capabilities including native LLM proxy mode, prompt token limits, per-user token quotas, semantic caching, circuit breaking, and multi-provider routing.

## Choosing the Right AI & Traffic Control Policy

| Goal | Recommended Policy / Pattern | Starting Sample |
| :--- | :--- | :--- |
| **Prompt burst protection** | `PromptTokenLimit` (`UseEffectiveCount: true`) | [`llm-proxy-mode-and-prompt-limits`](../samples/llm-proxy-mode-and-prompt-limits.md) |
| **Per-app or per-user token budgets** | `LLMTokenQuota` + API Product LLM quotas | [`llm-token-limits-v2`](../samples/llm-token-limits-v2.md), [`llm-proxy-mode-and-prompt-limits`](../samples/llm-proxy-mode-and-prompt-limits.md) |
| **Reduce repeated LLM latency & cost** | `SemanticCacheLookup` + `SemanticCachePopulate` | [`llm-semantic-cache-v2`](../samples/llm-semantic-cache-v2.md) |
| **Multi-region resilience & failover** | Rolling-window circuit breaker + multi-provider routing | [`llm-circuit-breaking`](../samples/llm-circuit-breaking.md), [`llm-routing`](../samples/llm-routing.md) |
| **Real-time streaming guardrails** | `EventFlow` + Model Armor SSE inspection | [`llm-sse-security`](../samples/llm-sse-security.md), [`llm-sse-logging`](../samples/llm-sse-logging.md) |
| **Standard REST caching & bursts** | `ResponseCache` and `SpikeArrest` | [`basic-caching`](../samples/basic-caching.md), [`spike-arrest`](../samples/spike-arrest.md) |
| **HTTP/2 gRPC & WebSockets** | Native streaming proxy passthrough | [`grpc`](../samples/grpc.md), [`websockets`](../samples/websockets.md) |

## Performance Guidelines

- **Favor native policies and MessageTemplates:** Built-in policies and `AssignMessage` `MessageTemplate` functions execute without allocating a Rhino JavaScript context on message processor threads.
- **Preserve streaming paths:** When serving Server-Sent Events (SSE) or large payloads, avoid buffering the full response body in global Flow Hooks and use native `EventFlow` policies for per-chunk inspection.
- **Use native AI Gateway policies:** Native `SanitizeUserPrompt`, `SanitizeModelResponse`, `SemanticCacheLookup`, `SemanticCachePopulate`, `PromptTokenLimit`, and `LLMTokenQuota` policies simplify configuration and lower per-request overhead.

<!-- BEGIN TRACK CTA: performance-ai -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 21 Performance and AI samples</strong>
    <p>Filter by policy name, authoring format, or Apigee X and Apigee Hybrid support in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=performance-ai">Open Performance and AI in Sample Explorer</a>
</div>
<!-- END TRACK CTA: performance-ai -->
