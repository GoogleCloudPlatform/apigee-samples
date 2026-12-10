<!-- cspell:ignore apihub -->
# Performance & AI

Runnable examples for low-latency caching, traffic smoothing, streaming protocols (SSE, gRPC, WebSockets), and Apigee AI Gateway capabilities including native LLM proxy mode, prompt token limits, per-user token quotas, semantic caching, circuit breaking, and multi-provider routing.

## Choosing the Right AI & Traffic Control Policy

| Goal | Recommended Policy / Pattern | Starting Sample |
| :--- | :--- | :--- |
| **Prompt burst protection** | `PromptTokenLimit` (`UseEffectiveCount: true`) | [`llm-proxy-mode-and-prompt-limits`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-proxy-mode-and-prompt-limits) |
| **Per-app or per-user token budgets** | `LLMTokenQuota` + API Product LLM quotas | [`llm-token-limits-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-token-limits-v2), [`llm-proxy-mode-and-prompt-limits`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-proxy-mode-and-prompt-limits) |
| **Reduce repeated LLM latency & cost** | `SemanticCacheLookup` + `SemanticCachePopulate` | [`llm-semantic-cache-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-semantic-cache-v2) |
| **Multi-region resilience & failover** | Rolling-window circuit breaker + multi-provider routing | [`llm-circuit-breaking`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-circuit-breaking), [`llm-routing`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-routing) |
| **Real-time streaming guardrails** | `EventFlow` + Model Armor SSE inspection | [`llm-sse-security`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-sse-security), [`llm-sse-logging`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-sse-logging) |
| **Standard REST caching & bursts** | `ResponseCache` and `SpikeArrest` | [`basic-caching`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/basic-caching), [`spike-arrest`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/spike-arrest) |

## Performance Guidelines

- **Favor native policies and MessageTemplates:** Built-in policies and `AssignMessage` `MessageTemplate` functions execute without allocating a Rhino JavaScript context on message processor threads.
- **Preserve streaming paths:** When serving Server-Sent Events (SSE) or large payloads, avoid buffering the full response body in global Flow Hooks and use native `EventFlow` policies for per-chunk inspection.
- **Use native AI Gateway policies:** Native `SanitizeUserPrompt`, `SanitizeModelResponse`, `SemanticCacheLookup`, `SemanticCachePopulate`, `PromptTokenLimit`, and `LLMTokenQuota` policies simplify configuration and lower per-request overhead.

## Active Samples

<!-- BEGIN GENERATED CATALOG: performance-ai -->
| Sample | Format | Platform | Summary |
| --- | --- | --- | --- |
| [`apigee-agent-skills`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apigee-agent-skills) | `agent-skills` | Apigee X & Hybrid | Self-contained pack of 7 progressive-disclosure agentskills.io proxy skills (AFT authoring, deploy/ops, security, performance, AI Gateway, API hub, and skill-based proxy review with aft_lint.py). |
| [`basic-caching`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/basic-caching) | `aft-yaml` | Apigee X & Hybrid | Caches upstream responses using Apigee's ResponseCache policy to reduce backend load and latency. |
| [`basic-quota`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/basic-quota) | `aft-yaml` | Apigee X & Hybrid | Enforces per-app API consumption quotas driven by Apigee API Product quota configuration. |
| [`extension-processor-grpc`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/extension-processor-grpc) | `xml-proxy` | Apigee X only | Integrates Apigee API management with Cloud Load Balancing Service Extensions for gRPC traffic. *(Advanced solution)* |
| [`extension-processor-http`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/extension-processor-http) | `xml-proxy` | Apigee X only | Integrates Apigee API management with Cloud Load Balancing Service Extensions for HTTP traffic. *(Advanced solution)* |
| [`grpc`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/grpc) | `xml-proxy` | Apigee X & Hybrid | Proxies native HTTP/2 gRPC traffic securely through Apigee to a gRPC service running on Cloud Run. |
| [`llm-circuit-breaking`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-circuit-breaking) | `aft-yaml` | Apigee X & Hybrid | Protects Vertex AI LLM endpoints with rolling-window quota circuit breaking and automatic secondary-region failover. |
| [`llm-function-calling`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-function-calling) | `aft-yaml` | Apigee X & Hybrid | Exposes a managed Apigee API proxy as a verified tool endpoint for Gemini function calling workflows. |
| [`llm-inference-gateway`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-inference-gateway) | `xml-proxy` | Apigee X & Hybrid | Pairs Apigee authorization and rate limiting with GKE Inference Gateway for self-hosted LLM workloads. *(Advanced solution)* |
| [`llm-logging`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-logging) | `aft-yaml` | Apigee X & Hybrid | Asynchronously logs structured LLM prompts and candidate responses to Google Cloud Logging via PostClientFlow. |
| [`llm-proxy-mode-and-prompt-limits`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-proxy-mode-and-prompt-limits) | `aft-yaml` | Apigee X only | Enforces PromptTokenLimit burst protection and per-user LLMTokenQuota with native LLM ProxyOperationMode and provider-native LLMResponse error formatting. |
| [`llm-routing`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-routing) | `aft-yaml` | Apigee X & Hybrid | Routes OpenAI-compatible chat completion requests across Vertex AI, Mistral, and HuggingFace using KVM-backed routing. |
| [`llm-security-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-security-v2) | `aft-yaml` | Apigee X & Hybrid | Protects LLM prompts and responses against prompt injection and unsafe content using native SanitizeUserPrompt and SanitizeModelResponse policies. |
| [`llm-semantic-cache-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-semantic-cache-v2) | `aft-yaml` | Apigee X & Hybrid | Caches semantically equivalent LLM responses using native SemanticCacheLookup and SemanticCachePopulate policies backed by Vertex AI Vector Search. |
| [`llm-sse-logging`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-sse-logging) | `aft-yaml` | Apigee X & Hybrid | Captures and logs Server-Sent Events (SSE) LLM token streams asynchronously to Google Cloud Logging. |
| [`llm-sse-security`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-sse-security) | `aft-yaml` | Apigee X & Hybrid | Inspects streaming Server-Sent Events (SSE) LLM responses in real time using Model Armor and EventFlow. |
| [`llm-token-limits-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-token-limits-v2) | `aft-yaml` | Apigee X & Hybrid | Enforces real-time LLM token consumption limits using API Product LLM quota configurations and native AFT YAML. |
| [`llm-vertexai-agent`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-vertexai-agent) | `aft-yaml` | Apigee X & Hybrid | Connects a Vertex AI Agent Builder agent to backend APIs governed and secured by an Apigee proxy. |
| [`mcp-proxy-governance`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/mcp-proxy-governance) | `aft-yaml` | Apigee X & Hybrid | Governs Model Context Protocol (MCP) tool access with ParsePayload, tiered API products, automatic tools/list filtering, and per-tool quotas. |
| [`spike-arrest`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/spike-arrest) | `aft-yaml` | Apigee X & Hybrid | Protects upstream backends from sudden request bursts using Apigee's SpikeArrest smoothing policy. |
| [`websockets`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/websockets) | `xml-proxy` | Apigee X & Hybrid | Proxies full-duplex WebSocket connections securely through Apigee to an echo server on Cloud Run. |
<!-- END GENERATED CATALOG: performance-ai -->
