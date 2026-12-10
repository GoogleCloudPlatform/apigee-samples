<!-- cspell:ignore apihub llms nosniff -->
# Security Lens

Reference implementations covering authentication, authorization, payload sanitization, threat protection, CORS, DLP de-identification, Model Armor prompt/response screening, and mutual TLS.

Agent index for this lens: [`llms-security.txt`](../llms-security.txt)

## Security Invariants Enforced Across Active References

- **Fail-closed auth:** `VerifyAPIKey`, `OAuthV2`, and `VerifyJWT` policies never run with `continueOnError="true"` unless immediately followed by an explicit `RaiseFault` guard.
- **No loopback header reflection:** `NoRoute` proxies build responses using `AssignMessage` with `AssignTo createNew="true"` so inbound request headers are never reflected back.
- **Sanitized fault handling:** `DefaultFaultRule` (`alwaysEnforce="true"`) strips `Server` and `X-Powered-By`, sets `X-Content-Type-Options: nosniff` and `Cache-Control: no-store`, and prevents backend stack trace leakage.
- **Guaranteed enforcement boundary:** Organization-wide SecOps guardrails belong in **Shared Flows + Flow Hooks** (non-bypassable and hot-fixable without redeploying proxies); proxy-local auth and mediation belong in individual proxy templates.

## Active Samples

<!-- BEGIN GENERATED CATALOG: security -->
<!-- END GENERATED CATALOG: security -->
