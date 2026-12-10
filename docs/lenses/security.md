<!-- cspell:ignore apihub nosniff -->
# Security

Decision guide and best practices for authentication, authorization, threat protection, CORS, Cloud DLP redaction, Model Armor prompt and response screening, mutual TLS, and Advanced API Security across Apigee X and Apigee Hybrid.

## Choosing the Right Security Pattern

| Requirement | Recommended Policy / Capability | Starting Sample |
| :--- | :--- | :--- |
| **App identification & quotas** | `VerifyAPIKey` + API Products | [`basic-quota`](../samples/basic-quota.md), [`apiproduct-operations`](../samples/apiproduct-operations.md) |
| **OAuth 2.0 tokens & scopes** | `OAuthV2` (`GenerateAccessToken`, `VerifyAccessToken`) | [`oauth-client-credentials`](../samples/oauth-client-credentials.md) |
| **External IdP / OIDC JWTs** | `VerifyJWT` with JWKS endpoint + API Product claim mapping | [`authorize-idp-access-tokens`](../samples/authorize-idp-access-tokens.md), [`json-web-tokens`](../samples/json-web-tokens.md) |
| **Private Google Cloud backends** | Outbound `GoogleIDToken` authentication | [`cloud-run`](../samples/cloud-run.md), [`cloud-functions`](../samples/cloud-functions.md) |
| **LLM & MCP protection** | `SanitizeUserPrompt`, `SanitizeModelResponse`, `ParsePayload` | [`llm-security-v2`](../samples/llm-security-v2.md), [`mcp-proxy-governance`](../samples/mcp-proxy-governance.md) |
| **Posture scoring & blocking** | Advanced API Security Risk Assessment v2 & Security Actions | [`advanced-api-security-actions-and-risk`](../samples/advanced-api-security-actions-and-risk.md) |
| **Mutual TLS (northbound & southbound)** | Cloud LB + Private CA / Apigee Keystores & Truststores | [`mtls-northbound`](../samples/mtls-northbound.md), [`mtls-southbound`](../samples/mtls-southbound.md) |

## Security Practices Applied Across Samples

- **Fail-closed authentication:** `VerifyAPIKey`, `OAuthV2`, and `VerifyJWT` run with `continueOnError="false"` (or pair explicit fault guards immediately after).
- **Clean loopback responses:** Loopback (`NoRoute`) proxies create fresh response messages (`AssignTo createNew="true"`) so inbound request headers are never echoed back.
- **Sanitized fault handling:** `DefaultFaultRule` (`alwaysEnforce="true"`) strips server fingerprint headers, sets `Cache-Control: no-store` and `X-Content-Type-Options: nosniff`, and returns structured error envelopes without leaking stack traces.
- **Organization-wide enforcement:** Apply mandatory cross-proxy security guardrails through **Shared Flows attached to Flow Hooks** so they remain non-bypassable and centrally updatable.

<!-- BEGIN TRACK CTA: security -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 21 Security samples</strong>
    <p>Filter by policy name, authoring format, or Apigee X and Apigee Hybrid support in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=security">Open Security in Sample Explorer</a>
</div>
<!-- END TRACK CTA: security -->
