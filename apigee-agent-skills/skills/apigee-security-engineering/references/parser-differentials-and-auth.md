<!-- cspell:ignore nosniff -->
# Parser Differentials, Auth, Crypto, TLS, and Injection Defense

## 1. Content-Type & Duplicate-Key Hardening

- **Pre-validate `Content-Type` before body policies:** On `POST`, `PUT`, and `PATCH` routes expecting JSON, reject missing or non-JSON `Content-Type` headers (for example, `text/plain` or `application/octet-stream`) with HTTP `415` before running `JSONThreatProtection`, `ExtractVariables`, or `OASValidation`.
- **Duplicate JSON keys:** RFC 8259 leaves duplicate object keys implementation-defined. `JSONThreatProtection` and default `OASValidation` do **not** reject duplicate keys, while `ExtractVariables` (first-key-wins) and `MessageTemplate` `jsonPath` (last-key-wins) can disagree with downstream backends. Choose the lowest-overhead defense for your architecture:
  1. *Fixed payload schema (AFT YAML):* Extract allowlisted fields and reconstruct a clean outbound JSON payload via `AssignMessage` using `{escapeJSON(...)}` so raw caller JSON never reaches the backend.
  2. *Arbitrary JSON schema (AFT YAML):* Run a bounded ES5 `'use strict'` IIFE single-pass RFC 8259 scanner in Rhino JS (`timeLimit <= 200` ms, capped payload length and depth, zero `.asJSON`, decoding `\uXXXX` escapes and rejecting `__proto__`/`constructor`/`prototype` plus duplicate keys at every nesting depth).
  3. *Ultra-high-TPS production or shared enforcement:* Use an `ExternalCallout` (gRPC to Cloud Run) or a standard XML bundle / Shared Flow backed by a stateless Jackson `STRICT_DUPLICATE_DETECTION` Java `BaseCallout`.
- **Unresolved variable hygiene:** Always set `IgnoreUnresolvedVariables` deliberately (`false` when missing security inputs must fail closed) and never read claims from `DecodeJWT` before `VerifyJWT` succeeds.

## 2. Authentication, Authorization, and IP Controls

- **`VerifyJWT`:** Pin allowed algorithms explicitly (`RS256`, `ES256`; never accept `none` or unpinned symmetric/asymmetric confusion). Always validate `Issuer`, `Audience`, and `JWKS` URI over HTTPS with `Enforce=true`.
- **`OAuthV2`:** Set `RFCCompliantRequestResponse=true`, keep access-token TTLs short, enforce scopes per operation (`VerifyAccessToken` `<Scope>`), and attach `Cache-Control: no-store` and `Pragma: no-cache` on token responses.
- **`HMAC` & `VerifyAPIKey`:** Prefer header/Authorization transport over query parameters so credentials do not appear in access logs or browser history.
- **`AccessControl`:** Understand proxy hops before trusting `X-Forwarded-For` or `True-Client-IP`; configure `<ValidateBasedOn>` explicitly so callers cannot spoof leftmost forwarded IP headers.

## 3. MessageTemplate Injection & SSRF Prevention

- **JSON/XML payload assembly:** Never interpolate raw user input directly into JSON or XML strings inside `AssignMessage`. Always wrap untrusted strings in `{escapeJSON(var)}` or `{escapeXML(var)}`.
- **Dynamic URLs and path segments:** Validate dynamic path or region parameters with an anchored regex (`^[a-z0-9._-]+$`) and reject `..`, `%2f`, `@`, or whitespace with HTTP `400` before routing. Disable `target.copy.pathsuffix` when routing to fixed target URLs.
- **Threat protection regexes:** In `RegularExpressionProtection`, account for URL-encoded slashes and case sensitivity (`(?i)`), and bound input sizes with `JSONThreatProtection` / `XMLThreatProtection`.

## 4. Outbound TLS / mTLS (`SSLInfo`)

- Always configure `<Enabled>true</Enabled>`, `<Enforce>true</Enforce>`, and `<IgnoreValidationErrors>false</IgnoreValidationErrors>` on outbound `HTTPTargetConnection` and `ServiceCallout` targets.
- For southbound mTLS, configure explicit `<ClientAuthEnabled>true</ClientAuthEnabled>`, `<KeyStore>`, `<KeyAlias>`, and `<TrustStore>` references rather than relying on permissive default trust behavior.
