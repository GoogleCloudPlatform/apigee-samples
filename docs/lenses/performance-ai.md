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
<!-- END GENERATED CATALOG: performance-ai -->
