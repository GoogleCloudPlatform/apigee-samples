<!-- cspell:ignore apihub llms -->
# Performance & AI Lens

Functional references for low-latency caching, traffic smoothing, streaming protocols (SSE, gRPC, WebSockets), and AI Gateway controls (Model Armor, semantic caching, LLM token quotas, circuit breaking, and multi-provider routing).

Agent index for this lens: [`llms-performance-ai.txt`](../llms-performance-ai.txt)

## Performance Practices Highlighted Here

- **Avoid blocking NIO threads:** Prefer native policies and `AssignMessage` `MessageTemplate` functions over Rhino JavaScript whenever possible.
- **Streaming preservation:** Avoid body-reading policies in global Flow Hooks when serving Server-Sent Events (SSE) or large streaming payloads; inspect SSE streams with native `EventFlow` policies.
- **v2 native AI policies:** Use native `SanitizeUserPrompt`, `SanitizeModelResponse`, `SemanticCacheLookup`, `SemanticCachePopulate`, and API Product LLM token quotas (deprecated v1 `ServiceCallout` samples are excluded from this table).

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
