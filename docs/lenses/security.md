<!-- cspell:ignore apihub nosniff -->
# Security

Runnable Apigee X and Apigee Hybrid examples covering authentication, authorization, threat protection, CORS, Cloud DLP redaction, Model Armor prompt and response screening, mutual TLS, and Advanced API Security.

## Choosing the Right Security Pattern

| Requirement | Recommended Policy / Capability | Starting Sample |
| :--- | :--- | :--- |
| **App identification & quotas** | `VerifyAPIKey` + API Products | [`basic-quota`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/basic-quota), [`apiproduct-operations`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apiproduct-operations) |
| **OAuth 2.0 tokens & scopes** | `OAuthV2` (`GenerateAccessToken`, `VerifyAccessToken`) | [`oauth-client-credentials`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/oauth-client-credentials) |
| **External IdP / OIDC JWTs** | `VerifyJWT` with JWKS endpoint + API Product claim mapping | [`authorize-idp-access-tokens`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/authorize-idp-access-tokens), [`json-web-tokens`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/json-web-tokens) |
| **Private Google Cloud backends** | Outbound `GoogleIDToken` authentication | [`cloud-run`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cloud-run), [`cloud-functions`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cloud-functions) |
| **LLM & MCP protection** | `SanitizeUserPrompt`, `SanitizeModelResponse`, `ParsePayload` | [`llm-security-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-security-v2), [`mcp-proxy-governance`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/mcp-proxy-governance) |
| **Posture scoring & blocking** | Advanced API Security Risk Assessment v2 & Security Actions | [`advanced-api-security-actions-and-risk`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/advanced-api-security-actions-and-risk) |

## Security Practices Applied Across Samples

- **Fail-closed authentication:** `VerifyAPIKey`, `OAuthV2`, and `VerifyJWT` run with `continueOnError="false"` (or pair explicit fault guards immediately after).
- **Clean loopback responses:** Loopback (`NoRoute`) proxies create fresh response messages (`AssignTo createNew="true"`) so inbound request headers are never echoed back.
- **Sanitized fault handling:** `DefaultFaultRule` (`alwaysEnforce="true"`) strips server fingerprint headers, sets `Cache-Control: no-store` and `X-Content-Type-Options: nosniff`, and returns structured error envelopes without leaking stack traces.
- **Organization-wide enforcement:** Apply mandatory cross-proxy security guardrails through **Shared Flows attached to Flow Hooks** so they remain non-bypassable and centrally updatable.

## Active Samples

<!-- BEGIN GENERATED CATALOG: security -->
| Sample | Format | Platform | Summary |
| --- | --- | --- | --- |
| [`advanced-api-security-actions-and-risk`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/advanced-api-security-actions-and-risk) | `aft-yaml` | Apigee X & Hybrid | Automates Risk Assessment v2 custom profiles, batchCompute scoring, monitoring conditions, multi-condition IP+ASN Security Actions, and Abuse Detection feedback. |
| [`apigee-agent-skills`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apigee-agent-skills) | `agent-skills` | Apigee X & Hybrid | Self-contained pack of 7 progressive-disclosure agentskills.io proxy skills (AFT authoring, deploy/ops, security, performance, AI Gateway, API hub, and skill-based proxy review with aft_lint.py). |
| [`apiproduct-operations`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apiproduct-operations) | `aft-yaml` | Apigee X & Hybrid | Enforces fine-grained path, HTTP method, and quota rules using Apigee API Product Operations and OAuth 2.0. |
| [`authorize-idp-access-tokens`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/authorize-idp-access-tokens) | `aft-yaml` | Apigee X & Hybrid | Validates JWKS-signed JWT access tokens from an external Identity Provider and maps claims to Apigee API Products. |
| [`basic-quota`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/basic-quota) | `aft-yaml` | Apigee X & Hybrid | Enforces per-app API consumption quotas driven by Apigee API Product quota configuration. |
| [`cel-evaluator`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cel-evaluator) | `java-callout` | Apigee X & Hybrid | Evaluates Common Expression Language (CEL) expressions safely inside an API proxy using a reusable Java Callout. |
| [`cloud-functions`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cloud-functions) | `aft-yaml` | Apigee X & Hybrid | Routes API requests securely to a private Cloud Functions HTTP trigger using Apigee GoogleIDToken authentication. |
| [`cloud-run`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cloud-run) | `aft-yaml` | Apigee X & Hybrid | Authenticates Apigee outbound traffic to a private Cloud Run service with GoogleIDToken and strict TLS. |
| [`cors`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cors) | `aft-yaml` | Apigee X & Hybrid | Handles browser preflight OPTIONS requests and injects CORS response headers using Apigee's native CORS policy. |
| [`data-deidentification`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/data-deidentification) | `aft-yaml` | Apigee X & Hybrid | Masks sensitive PII fields in JSON and XML payloads using Google Cloud DLP (Sensitive Data Protection). |
| [`json-web-tokens`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/json-web-tokens) | `aft-yaml` | Apigee X & Hybrid | Generates and validates signed HS256/RS256 JSON Web Tokens using Apigee's out-of-the-box JWT policies. |
| [`llm-inference-gateway`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-inference-gateway) | `xml-proxy` | Apigee X & Hybrid | Pairs Apigee authorization and rate limiting with GKE Inference Gateway for self-hosted LLM workloads. *(Advanced solution)* |
| [`llm-proxy-mode-and-prompt-limits`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-proxy-mode-and-prompt-limits) | `aft-yaml` | Apigee X only | Enforces PromptTokenLimit burst protection and per-user LLMTokenQuota with native LLM ProxyOperationMode and provider-native LLMResponse error formatting. |
| [`llm-security-v2`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-security-v2) | `aft-yaml` | Apigee X & Hybrid | Protects LLM prompts and responses against prompt injection and unsafe content using native SanitizeUserPrompt and SanitizeModelResponse policies. |
| [`llm-sse-security`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-sse-security) | `aft-yaml` | Apigee X & Hybrid | Inspects streaming Server-Sent Events (SSE) LLM responses in real time using Model Armor and EventFlow. |
| [`mcp-proxy-governance`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/mcp-proxy-governance) | `aft-yaml` | Apigee X & Hybrid | Governs Model Context Protocol (MCP) tool access with ParsePayload, tiered API products, automatic tools/list filtering, and per-tool quotas. |
| [`mtls-northbound`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/mtls-northbound) | `xml-proxy` | Apigee X only | Configures client certificate mutual TLS (mTLS) at the Global Load Balancer using Google Cloud Private CA. *(Advanced solution)* |
| [`mtls-southbound`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/mtls-southbound) | `xml-proxy` | Apigee X & Hybrid | Secures Apigee-to-backend connections with mutual TLS using Apigee Keystores, Truststores, and references. *(Advanced solution)* |
| [`oauth-client-credentials`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/oauth-client-credentials) | `aft-yaml` | Apigee X & Hybrid | Issues short-lived OAuth 2.0 opaque bearer tokens and enforces read/write scopes across HTTP methods. |
| [`spike-arrest`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/spike-arrest) | `aft-yaml` | Apigee X & Hybrid | Protects upstream backends from sudden request bursts using Apigee's SpikeArrest smoothing policy. |
| [`threat-protection`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/threat-protection) | `aft-yaml` | Apigee X & Hybrid | Blocks malformed JSON/XML payloads and injection patterns using JSONThreatProtection, XMLThreatProtection, and RegularExpressionProtection. |
<!-- END GENERATED CATALOG: security -->
