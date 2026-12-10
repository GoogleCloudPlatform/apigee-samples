<!-- cspell:ignore bidi ContinuousScan DataCapture ErrorEvent EventFlow FunctionCallSource FunctionResponseSource jsonPath KeepAlive llmopgrp MessageTemplate payloadopgrp postClientFlow -->
# Native MCP and LLM Proxy Policies Reference

## 1. Native MCP Proxy Governance (`ProxyOperationMode=MCP`)

- Configure `proxyOperationMode: { value: MCP }` on `template.yaml` to parse JSON-RPC 2.0 MCP requests natively.
- Attach `ParsePayload` (`Protocol: MCP`) in `PreFlow` Request **before** `VerifyAPIKey` so Apigee populates the requested tool/operation name before API Product authorization runs.
- Enforce per-tool authorization and independent rate limits using API Product `payloadOperationGroup` entries. Because `apigeecli products create` does not yet expose `--payloadopgrp`, create or update MCP API Products directly via Apigee Management REST (`POST` / `PUT /v1/organizations/$PROJECT/apiproducts`).
- **One operation per `operationConfig` entry:** Apigee rejects multiple operations inside one `payloadOperationGroup.operationConfigs[]` entry (`InvalidPayloadOperationSize`). Define one `operationConfigs` entry per authorized MCP operation (`tools/list`, `server/discover`, `tools/call/<tool_name>`), with its own `quota` block for independent per-tool limits:

```json
{
  "name": "mcp-analyst-product",
  "displayName": "MCP Analyst Tier",
  "approvalType": "auto",
  "environments": ["dev"],
  "payloadOperationGroup": {
    "operationConfigType": "proxy",
    "operationConfigs": [
      { "apiSource": "billing-mcp", "operations": [{ "operation": "tools/list" }] },
      { "apiSource": "billing-mcp", "operations": [{ "operation": "server/discover" }] },
      {
        "apiSource": "billing-mcp",
        "operations": [{ "operation": "tools/call/list_invoices" }],
        "quota": { "limit": "20", "interval": "1", "timeUnit": "minute" }
      }
    ]
  }
}
```

- **MCP lifecycle calls (`initialize`, `notifications/initialized`, `ping`):** Authorize only the methods your clients send; unauthorized tools are automatically stripped from `tools/list` responses by Apigee.
- Scan tool inputs and outputs with Model Armor (`FunctionCallSource` and `FunctionResponseSource` where applicable) to catch indirect prompt injections returned by external tools.

## 2. Native LLM Proxy Mode (`ProxyOperationMode=LLM`) and `LLMTokenQuota`

- Set `proxyOperationMode: { value: LLM }` in `template.yaml`. Note that Apigee X uses `<ProxyOperationMode defaultFormat="OPENAI_CHAT_COMPLETIONS">LLM</ProxyOperationMode>` on the imported proxy descriptor to format request-path faults when no target route runs; check or patch the imported revision ZIP if your `gcloud` release emits `defaultLlmProvider` instead of `defaultFormat`.
- Pair `PromptTokenLimit` (`UseEffectiveCount: true`) with `LLMTokenQuota` to block oversized single prompts immediately while enforcing rolling token budgets per API Product or per end-user `Identifier` (for example, `request.header.x-user-id`).
- **`OAuthV2` vs. `VerifyAPIKey` quota variable prefixes:** Always match the `LLMTokenQuota` `<Allow>` / `<Interval>` / `<TimeUnit>` `countRef`/`ref` variables to the auth policy you actually attach:

| Auth Policy | API Product LLM Quota Variable Prefix |
| :--- | :--- |
| `VerifyAPIKey` (`name="VA-Key"`) | `verifyapikey.VA-Key.apiproduct.developer.llmQuota.{limit,interval,timeunit}` |
| `OAuthV2` (`VerifyAccessToken`) | `apiproduct.developer.llmQuota.{limit,interval,timeunit}` (unprefixed) |

- Note that `llmOperationGroup` on API Products does **not** accept `operationConfigType` (unlike `operationGroup` and `payloadOperationGroup`).
- Use `<LLMResponse>` inside `FaultRules` (and keep `DefaultFaultRule` `alwaysEnforce: true` for security headers) so `401`/`403`/`429`/`400` responses return valid OpenAI-compatible JSON error envelopes.

## 3. Model Armor, Dual Buffered + SSE Streaming, and Telemetry

- **Non-streaming requests:** Run `SanitizeUserPrompt` on the request path and `SanitizeModelResponse` on the response path, returning a sanitized `400` or `403` on filter matches. Run `PromptTokenLimit` and `LLMTokenQuota` before `SanitizeUserPrompt` so quota-exhausted bursts do not consume Model Armor calls.
- **SSE streaming requests (`ContinuousScan`):** Set `<ContinuousScan>true</ContinuousScan>` and `continueOnError="false"` on `SanitizeModelResponse` inside `<EventFlow content-type="text/event-stream"><Response>` so Apigee opens one bidirectional gRPC `StreamSanitizeModelResponse` session per stream, holds frames in FIFO order until confirmed clean, and drops unsafe frames immediately with zero leakage.
- **Never put spaces after commas in `jsonPath(...)`:** Write `{jsonPath('$.candidates[-1].content.parts[-1].text',response.event.current.data,true)}` (no spaces after commas) because leading spaces are parsed as part of the variable name and silently return empty string (`SEC-006`).
- **Dual buffered + SSE proxy on one endpoint:**
  - Guard buffered `PostFlow` response steps (such as non-streaming `SanitizeModelResponse` or response `AssignMessage` body reads) with `not (response.header.Content-Type =| "text/event-stream")` so SSE responses are never accidentally buffered.
  - Inside `EventFlow`, Apigee allows `SanitizeModelResponse`, `DataCapture`, `LLMTokenQuota`, `MessageLogging`, `PublishMessage`, `JavaScript`, `RaiseFault`, `ServiceCallout`, `ExternalProcessor`, and cache policies (NOT `AssignMessage`). Place `DataCapture` or `LLMTokenQuota` (`CountOnly`) after `SanitizeModelResponse` so they see only verified, released events.
  - When testing `SanitizeModelResponse` `ContinuousScan` on a proxy that also enforces `SanitizeUserPrompt`, do not include the raw blocked artifact in the user prompt (which `SanitizeUserPrompt` intercepts first); prompt the model to produce a safe-prompt / blocked-output response or toggle a dedicated test header/route in dev.
- **Async latency & token Cloud Logging (`PostClientFlow`):** Use an explicit `endpoints:` list in AFT YAML (never `defaultEndpoint`) and attach `MessageLogging` (`<CloudLogging>`) in `PostClientFlow`. Capture raw Apigee timing variables (`client.received.start.timestamp`, `target.sent.start.timestamp`, `target.received.end.timestamp`, `client.sent.end.timestamp`) alongside token variables using `{escapeJSON(...)}` on untrusted string fields.
- Keep global Flow Hooks header-only so streaming is never downgraded to buffered mode.
