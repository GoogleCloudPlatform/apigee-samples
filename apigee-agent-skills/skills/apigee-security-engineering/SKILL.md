---
name: apigee-security-engineering
description: Enforces zero-trust security rules for Apigee proxies, Shared Flows, JavaScript, and Java callouts, preventing Content-Type bypasses, JSON duplicate-key differentials, HPP, SSRF, FaultRule leaks, and auth misconfigurations.
---

<!-- cspell:ignore aftlint nosniff -->

# Apigee Security Engineering

Apply these mandatory rules whenever designing, authoring, or reviewing Apigee API proxies, Shared Flows, Rhino JavaScript callouts, or Java `BaseCallout` extensions.

## 1. Enforcement Boundary: Shared Flows vs. AFT Features

- **Guaranteed org/env enforcement:** Put non-bypassable SecOps controls (global TLS/header hardening, baseline auth, abuse controls, compliance logging) in **Shared Flows attached to Flow Hooks** so app teams cannot bypass them and security teams can roll out hotfixes without redeploying every proxy.
- **Proxy-local modularization and reuse:** Use **AFT templates and features** for proxy-specific authentication, schema validation, and mediation, coexisting with Shared Flows via `FlowCallout`.

## 2. Top Runtime Security Rules (Core Checklist)

1. **Block silent `Content-Type` bypasses:** `JSONThreatProtection`, `XMLThreatProtection`, `ExtractVariables` JSON/XML payloads, and `OASValidation` skip payload inspection silently when `Content-Type` does not match `application/json` or `application/xml`. Enforce an explicit `RaiseFault` (`415 Unsupported Media Type`) on mutating verbs when `request.header.Content-Type` does not match the expected media type.
2. **Defend against JSON duplicate-key parser differentials:** Upstream services and proxy JSONPath evaluators can disagree on first-key-wins vs. last-key-wins for duplicate JSON keys. Reject duplicate keys on security-sensitive payloads (via strict schema/policy validation or a bounded Jackson `STRICT_DUPLICATE_DETECTION` Java callout) and never rely on unvalidated raw JSON extraction for authorization decisions.
3. **Prevent HTTP Parameter and Header Pollution (HPP):** Single-value accessors read only the first header or query parameter while backends may read the last or join them. Reject requests with `request.queryparam.<name>.values.count > 1` (or `.header.<name>.values.count > 1`) on security-sensitive inputs.
4. **Fail closed on authentication:** Never set `continueOnError="true"` on `VerifyAPIKey`, `OAuthV2`, `VerifyJWT`, or `VerifyIAM` without an immediate explicit `RaiseFault` guard. Never trust `DecodeJWT` claims for authorization.
5. **Isolate secrets in `private.*`:** Store keys, secrets, and tokens exclusively in `private.*` flow variables so Apigee Debug/Trace masks them automatically.
6. **Prevent loopback header reflection (`NoRoute`):** Always set `AssignTo createNew="true" transport="http" type="response"` on normal response `AssignMessage` policies in `NoRoute` proxies. Guard preflight `OPTIONS` requests cleanly so auth/validation policies do not break CORS or bypass unintended routes.
7. **Prevent SSRF and path traversal:** Strict-regex allowlist any dynamic target host, region, model ID, or path segment before interpolating into `TargetEndpoint` URLs or `ServiceCallout` templates. Use `encodeURI` / `escapeJSON` / `escapeXML` `MessageTemplate` functions when constructing dynamic payloads or query strings.
8. **Harden outbound TLS and CORS:** Set `SSLInfo` `Enabled=true`, `Enforce=true`, `IgnoreValidationErrors=false` with explicit truststores for mTLS. Never combine `CORS` `AllowOrigins="*"` with `AllowCredentials="true"`.
9. **Sanitize every fault without using `RaiseFault` inside `FaultRules`:** Use `AssignMessage` (never `RaiseFault`) inside `FaultRules` and `DefaultFaultRule` (`alwaysEnforce="true"`), stripping `Server`/`X-Powered-By` and setting `X-Content-Type-Options: nosniff` and `Cache-Control: no-store`.
10. **Set `stopPayloadProcessing="false"` on multi-XPath `XMLPayload` extraction** when extracting multiple XML fields so earlier misses do not silently skip later variables.

## 3. Deep-Dive References (Load When Needed)

- [Parser Differentials, Auth, Crypto, TLS, and Injection Defense](references/parser-differentials-and-auth.md)
- [FaultRules Evaluation Order, Rhino JS Sandbox, and Thread-Safe Java Callouts](references/fault-rules-and-callouts.md)
