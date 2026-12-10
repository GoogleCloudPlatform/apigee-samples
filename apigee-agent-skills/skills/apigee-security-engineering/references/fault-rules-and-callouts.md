<!-- cspell:ignore nosniff -->
# FaultRules Evaluation Order, Rhino JS Sandbox, and Java Callout Security

## 1. FaultRules Architecture (Zero Information Leakage)

- **Asymmetric evaluation order:**
  - In **`ProxyEndpoint`**, `<FaultRules>` evaluate **bottom-up** (last matching rule wins).
  - In **`TargetEndpoint`**, `<FaultRules>` evaluate **top-down** (first matching rule wins).
- **Never use `RaiseFault` inside `FaultRules` or `DefaultFaultRule`:** Executing `RaiseFault` during fault handling triggers recursive/aborted fault state and can bypass `DefaultFaultRule` header sanitization. Always use `AssignMessage` inside `FaultRules` and `DefaultFaultRule`.
- **Always enforce a catch-all `DefaultFaultRule`:** Set `<AlwaysEnforce>true</AlwaysEnforce>`, guard intentional `RaiseFault` errors (`fault.name != "RaiseFault"` or policy-specific failed flags), remove `Server` and `X-Powered-By`, add `X-Content-Type-Options: nosniff` and `Cache-Control: no-store`, and return a standardized generic error JSON payload without internal stack traces or target URLs.

## 2. Hardened Rhino JavaScript Callouts

Use Rhino JS only when native policies and `MessageTemplate` functions cannot satisfy the requirement:

1. Wrap all code in `(function() { 'use strict'; ... })();` to prevent global scope leakage across cached Rhino contexts.
2. Bound `<Javascript timeLimit="200">` (<= 200 ms) and enforce maximum input size before parsing.
3. Never call `.content.asJSON` or `.content.asXML`; read the raw string once via `context.getVariable('request.content')` and parse inside `try/catch` with `JSON.parse`.
4. Guard against prototype pollution (`__proto__`, `constructor`, `prototype`) when copying keys from untrusted JSON objects.
5. Read secrets exclusively from `private.*` variables and never log raw secrets or authorization headers.

## 3. Hardened Java Callouts (`BaseCallout`)

1. **Strict statelessness:** Apigee instantiates a single callout object shared across concurrent worker threads. Never store per-request data, mutable collections, or non-thread-safe JCA objects (`Cipher`, `Mac`, `MessageDigest`, `Signature`) in instance fields; instantiate JCA primitives per execution (or via carefully scoped `ThreadLocal` when justified) while sharing immutable pre-compiled `Pattern` and `ObjectMapper` instances.
2. **Constant-time comparisons:** Always compare HMACs, digests, or shared secrets using `MessageDigest.isEqual(...)`, never `String.equals(...)`.
3. **Hardened parsers:** Enable `StreamReadFeature.STRICT_DUPLICATE_DETECTION` on Jackson `ObjectMapper`, enforce nesting/string-length `StreamReadConstraints`, and disable external entities (`disallow-doctype-decl`, `external-general-entities=false`, `external-parameter-entities=false`) on XML parsers to prevent XXE.
4. **Exception sanitization:** Catch exceptions cleanly, store diagnostic codes in `private.*` variables when needed, and never write raw Java stack traces into `message.content` or response headers.
