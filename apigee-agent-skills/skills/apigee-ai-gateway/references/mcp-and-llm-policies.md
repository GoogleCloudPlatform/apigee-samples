# Native MCP and LLM Proxy Policies Reference

## 1. Native MCP Proxy Governance (`ProxyOperationMode=MCP`)

- Configure `ProxyOperationMode=MCP` on the proxy endpoint to parse JSON-RPC MCP requests natively.
- Attach `ParsePayload` in the request `PreFlow` to extract the JSON-RPC method (`tools/call`, `tools/list`, `resources/read`) and requested tool name.
- Enforce per-tool authorization using API Product `payloadOperationGroup` entries so specific developer apps or agents can invoke only approved MCP tools.
- Scan tool inputs and outputs with Model Armor (`FunctionCallSource` and `FunctionResponseSource` where applicable) to catch indirect prompt injections returned by external tools.

## 2. Native LLM Proxy Mode (`ProxyOperationMode=LLM`)

- Use `ProxyOperationMode=LLM` (with `defaultLlmProvider` in AFT YAML) to normalize provider-aware request/response handling.
- Pair `PromptTokenLimit` with `LLMTokenQuota` to block oversized single prompts immediately while enforcing rolling token budgets per API Product or per end-user `Identifier`.
- Use `LLMResponse` inside fault handling to format 401/403/429/400 errors in the caller's expected provider schema (for example, OpenAI-compatible error envelopes) without leaking internal Apigee error payloads.

## 3. Model Armor & SSE Streaming

- For non-streaming requests, run `SanitizeUserPrompt` on the request path and `SanitizeModelResponse` on the response path, returning a sanitized `400` or `403` when Model Armor flags a match (`sanitization.failed` / match state).
- For SSE streaming responses, inspect chunks inside `EventFlow` (`SanitizeModelResponse` streaming mode + `DataCapture` + `ErrorEvent`) while keeping global Flow Hooks header-only so streaming is never downgraded to buffered mode.
