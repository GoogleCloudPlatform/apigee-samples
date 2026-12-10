---
name: apigee-aft-authoring
description: Authors clean Apigee Feature Templates (AFT YAML) for gcloud apigee apis import, applies the Shared Flows vs. AFT enforcement boundary, and avoids gcloud AFT compiler pitfalls.
---

<!-- cspell:ignore aftlint apihub defaultEndpoint postClientFlow -->

# Apigee Feature Templates (AFT YAML) Authoring

Use this skill when designing or authoring Apigee API proxies using `template.yaml` and `features/*.yaml` deployed via `gcloud apigee apis import --from-template`.

## 1. Guaranteed Enforcement vs. Modularization and Reuse

Always apply this architectural boundary before choosing AFT features vs. Shared Flows:

- **Guaranteed org/env enforcement -> Shared Flows + Flow Hooks:** Use Shared Flows attached to Flow Hooks for non-bypassable SecOps guardrails, compliance logging, and zero-redeploy fleet updates across hundreds of proxies. Consolidate FlowHook steps aggressively to limit Prometheus metric cardinality and avoid reading request/response bodies globally (which disables streaming).
- **Proxy-local modularization and reuse -> AFT Templates and Features:** Use AFT YAML for clean, readable proxy definitions with atomic revision history and pinned rollbacks. AFT proxies coexist cleanly with Shared Flows by invoking them through `FlowCallout` policies.
- **Avoid forced multi-feature Lego composition:** Do not over-engineer deeply nested multi-feature AFT merge trees. Because Apigee flows share mutable runtime state (variables, streaming flags, FaultRules) and `gcloud`'s AFT compiler has merge limitations, synthesize one clean, cohesive proxy guided by 2 to 3 verified functional references instead of stacking opaque features.

## 2. When to Stay on Standard XML Bundles

Do not force AFT YAML when a proxy requires capabilities unsupported by `gcloud apigee apis import --from-template`:

- Shared Flows (`sharedflowbundle/`)
- Compiled JavaCallout `.jar` binaries (`apiproxy/resources/java/`)
- `ProxyEndpoint` `HTTPProxyConnection.Properties` streaming settings

## 3. Core AFT YAML Rules

1. **Top-level schema:** Every template declares `gateway: apigee`, `schemaVersion: 1.0.0`, `name`, `type: template`, and `features: [...]`. Every feature declares `gateway: apigee`, `schemaVersion: 1.0.0`, `name`, `type: feature`.
2. **Single-mode `Flow` (`Request` XOR `Response`) and unique flow names:** Split request and response steps into separate flow entries (`mode: Request` and `mode: Response`), and never reuse the same flow `name` across `Request` and `Response` modes inside one endpoint or target (use `PreFlow` Request + `PostFlow` Response, or distinct names).
3. **Quote XML-mapped booleans in `metadata:`:** Write `async: 'false'`, `continueOnError: 'false'`, and `enabled: 'true'` as quoted strings for predictable XML serialization.
4. **Explicit `endpoints:` for `postClientFlow`:** `defaultEndpoint` silently drops `postClientFlow` in `gcloud`. Whenever a proxy uses `MessageLogging` in `PostClientFlow`, declare an explicit `endpoints:` list instead of `defaultEndpoint`.
5. **Loopback (`NoRoute`) response isolation:** Always include `AssignTo` with `createNew: 'true'`, `transport: http`, and `type: response` on normal response `AssignMessage` policies so inbound headers never echo back.
6. **Deploy-time parameter substitution:** Because `gcloud apigee apis import --from-template` lacks a `--parameters` flag, copy `template.yaml` and `features/` into a `mktemp -d` staging directory and substitute parameter defaults safely with `awk` rather than mutating tracked repo files.

## 4. Detailed Compiler Quirks Reference

Read [references/gcloud-aft-quirks.md](references/gcloud-aft-quirks.md) before using feature `uid` scoping, `priority`, `httpTargetConnection`, or `ProxyOperationMode` (`LLM` / `MCP`).
