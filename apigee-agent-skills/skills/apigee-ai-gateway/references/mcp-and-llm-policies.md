<!-- cspell:ignore bidi ContinuousScan DataCapture ErrorEvent EventFlow FunctionCallSource FunctionResponseSource jsonPath KeepAlive MessageTemplate -->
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
- For SSE streaming responses, set `<ContinuousScan>true</ContinuousScan>` and `continueOnError="false"` on `SanitizeModelResponse` inside `<EventFlow content-type="text/event-stream"><Response>` so Apigee opens one bidirectional gRPC `StreamSanitizeModelResponse` session per stream, holds frames in FIFO order until confirmed clean, and drops unsafe frames immediately with zero leakage.
- Pair `LLMResponseSource` with `FunctionCallSource` on `response.event.current.data` to cover both text tokens and streamed tool-call arguments. **Never put spaces after commas inside `MessageTemplate` `jsonPath(...)` calls** (write `{jsonPath('$.candidates[-1].content.parts[-1].text',response.event.current.data,true)}`, not `', response.event.current.data, true'`) because leading spaces are treated as part of the variable name and silently return empty string.
- Add `<KeepAlive interval="15">: keep-alive</KeepAlive>` and `<ErrorEvent>` inside `<EventFlow><Response>` for long-running model streams, and place `DataCapture` or `LLMTokenQuota` after `SanitizeModelResponse` so downstream steps observe only verified, released events. Keep `AssignMessage` out of `EventFlow` (Apigee allows `SanitizeModelResponse`, `DataCapture`, `LLMTokenQuota`, `MessageLogging`, `PublishMessage`, `JavaScript`, `RaiseFault`, `ServiceCallout`, `ExternalProcessor`, and cache policies in `EventFlow`).
- Keep global Flow Hooks header-only so streaming is never downgraded to buffered mode.
