---
name: apigee-proxy-review
description: Standalone Python skill-based replacement for apigeelint combining bundled deterministic aft_lint.py checks with a semantic Apigee security, performance, and Shared Flows vs. AFT architecture audit.
---

<!-- cspell:ignore aftlint apigeelint defaultEndpoint nosniff postClientFlow -->

# Apigee Proxy Review (Standalone Python `apigeelint` Replacement)

Use this skill to audit Apigee Feature Template (AFT YAML) proxies, legacy XML `apiproxy/` bundles, Shared Flows, and Rhino JS resources with zero Node.js dependencies.

## Step 1: Run Deterministic Tier 1 Checker (`scripts/aft_lint.py`)

Execute the bundled Python 3 checker (requires only Python stdlib + PyYAML):

```bash
# For customer repositories (skips apigee-samples /v1/samples/ basePath check):
python3 scripts/aft_lint.py --skip-ex001 --include-xml --format json <proxy-dir>

# Inside apigee-samples (enforces EX-001 /v<N>/samples/ basePath):
python3 scripts/aft_lint.py --strict --include-xml <sample-dir>
```

### Deterministic Rules Covered

- **AFT schema & compiler checks (`AFT-001`..`AFT-010`):** Duplicate/invalid single-mode `Flow` (including reusing the same flow `name` across `Request` and `Response`), `uid` parameter drift, `defaultEndpoint.postClientFlow` silent drop, `EqualPriorityConflict`, unquoted YAML booleans in XML `metadata:`, missing schema keys/feature files, `EventFlow` streaming caveats, nested `jsonPath()` inside `firstnonnull()`, `FlowCallout` missing `SharedFlowBundle`, and `policy.name` vs. `metadata.name` mismatches.
- **Bundle referential graph (`BN005`, `BN010`, `PD001`, `TD004`):** Unattached policies, dangling policy step references, undefined route targets, and empty target connections.
- **Deterministic security & performance (`SEC-001`, `SEC-003`..`SEC-010`, `PERF-001`, `JS-001`):** Loopback `NoRoute` `AssignMessage` missing `createNew='true'`, fail-open auth (`continueOnError='true'`), hardcoded secrets, wildcard `CORS` + credentials, `jsonPath(...)` comma whitespace, `RaiseFault` inside `FaultRules`/`DefaultFaultRule`, `SSLInfo.IgnoreValidationErrors='true'`, `VerifyAPIKey` placed before `ParsePayload` in MCP mode, `OAuthV2` + `verifyapikey.*` quota prefix mismatch, JS `timeLimit > 200ms`, and Rhino `.asJSON`/`.asXML`.

## Step 2: Run Semantic Tier 2 Audit

After fixing all Tier 1 deterministic findings, audit every concern that static graph checks cannot prove:

1. **Shared Flows vs. AFT architecture boundary:** Verify org/env SecOps guardrails are enforced via **Shared Flows + Flow Hooks** (guaranteed enforcement, consolidated steps to minimize Prometheus cardinality and preserve streaming) rather than expecting individual app teams to opt into AFT features, while proxy-local reuse stays cleanly in AFT templates (coexisting via `FlowCallout`).
2. **Parser-differential & Content-Type defenses:** Confirm mutating routes reject unexpected `Content-Type` headers before `JSONThreatProtection` / `XMLThreatProtection` / `OASValidation`, protect against duplicate JSON keys on auth-sensitive payloads, and reject HTTP Parameter Pollution (`.values.count > 1`).
3. **SSRF & injection safety:** Confirm dynamic target URLs, regions, or model IDs are strictly allowlisted by anchored regex and dynamic JSON/XML payloads use `escapeJSON` / `escapeXML`.
4. **FaultRules correctness:** Confirm `RaiseFault` is never placed inside `FaultRules` or `DefaultFaultRule`, `ProxyEndpoint` (bottom-up) vs. `TargetEndpoint` (top-down) rule order is intentional, and `DefaultFaultRule` sanitizes headers (`X-Content-Type-Options: nosniff`, `Cache-Control: no-store`, strips `Server`/`X-Powered-By`) without masking intended `RaiseFault` responses.
5. **Custom code & runtime efficiency:** Confirm custom logic follows the 5-rung ladder (native policies -> `MessageTemplate` -> CEL/`ExternalCallout` -> scoped `'use strict'` IIFE Rhino JS -> stateless thread-safe Java `BaseCallout`).

## Output Format

Report findings grouped by severity (**Critical**, **High**, **Medium**, **Low**), citing exact file paths, rule IDs (for Tier 1), behavioral impact, and minimal copy-paste fixes.
