<!-- cspell:ignore apihub ContinuousScan DataCapture ErrorEvent FunctionCallSource KeepAlive mcpTool -->
# AI Gateway & Agents

Decision guide and runtime patterns for governing LLMs and AI agents with Apigee, including native LLM proxy mode, prompt burst limits, per-user token quotas, Vertex AI semantic caching, Model Armor screening, multi-provider routing, circuit breaking, SSE streaming guardrails, and Model Context Protocol (MCP) tool governance.

## Choosing the Right AI Gateway & Agent Pattern

| Goal | Recommended Policy / Pattern | Starting Sample |
| :--- | :--- | :--- |
| **Prompt burst protection** | `PromptTokenLimit` (`UseEffectiveCount: true`) + `LLMResponse` | [`llm-proxy-mode-and-prompt-limits`](../samples/llm-proxy-mode-and-prompt-limits.md) |
| **Per-app or per-user token budgets** | `LLMTokenQuota` + API Product LLM quotas | [`llm-token-limits-v2`](../samples/llm-token-limits-v2.md), [`llm-proxy-mode-and-prompt-limits`](../samples/llm-proxy-mode-and-prompt-limits.md) |
| **Prompt injection & content screening** | Native `SanitizeUserPrompt` + `SanitizeModelResponse` (Model Armor) | [`llm-security-v2`](../samples/llm-security-v2.md), [`llm-sse-security`](../samples/llm-sse-security.md) |
| **Reduce repeated LLM latency & cost** | `SemanticCacheLookup` + `SemanticCachePopulate` | [`llm-semantic-cache-v2`](../samples/llm-semantic-cache-v2.md) |
| **Multi-region failover & provider routing** | Rolling-window circuit breaker + KVM-driven routing | [`llm-circuit-breaking`](../samples/llm-circuit-breaking.md), [`llm-routing`](../samples/llm-routing.md) |
| **MCP tool authorization & quotas** | `ParsePayload` + `payloadOperationGroup` + automatic `tools/list` filtering | [`mcp-proxy-governance`](../samples/mcp-proxy-governance.md) |
| **Agentic tool & skill discovery** | API hub `mcp-api` registration + native `mcpTool` schemas | [`apihub-mcp-and-skills-registry`](../samples/apihub-mcp-and-skills-registry.md) |
| **Managed tools for Gemini & Vertex AI** | Apigee proxy backing Vertex AI agents and GKE Inference Gateway | [`llm-vertexai-agent`](../samples/llm-vertexai-agent.md), [`llm-function-calling`](../samples/llm-function-calling.md), [`llm-inference-gateway`](../samples/llm-inference-gateway.md) |

## AI Gateway Guidelines

- **Use native AI Gateway policies:** Native `SanitizeUserPrompt`, `SanitizeModelResponse`, `SemanticCacheLookup`, `SemanticCachePopulate`, `PromptTokenLimit`, `LLMTokenQuota`, and `ParsePayload` simplify configuration and reduce per-request overhead compared to custom scripting.
- **Return provider-native error envelopes:** Use `ProxyOperationMode=LLM` and `<LLMResponse>` in `FaultRules` so blocked requests return valid OpenAI Chat Completions error JSON that downstream SDKs handle cleanly.
- **Preserve SSE streaming paths:** Use `EventFlow` policies (`SanitizeModelResponse` with `<ContinuousScan>true</ContinuousScan>`, `FunctionCallSource`, `DataCapture`, `KeepAlive`, and `ErrorEvent`) for continuous Model Armor inspection and verified-event telemetry rather than buffering full streaming responses or writing custom JavaScript chunk parsers.

<!-- BEGIN TRACK CTA: ai-gateway -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 15 AI Gateway & Agents samples</strong>
    <p>Filter by policy name, authoring format, or platform compatibility in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=ai-gateway">Open AI Gateway & Agents in Sample Explorer</a>
</div>
<!-- END TRACK CTA: ai-gateway -->
