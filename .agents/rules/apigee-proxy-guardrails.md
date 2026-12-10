<!-- cspell:ignore aftlint apihub defaultEndpoint guardrails llmopgrp nosniff opgrp postClientFlow propertyset subflow -->
# Apigee Proxy Authoring Guardrails

Apply these engineering rules whenever authoring, migrating, or reviewing Apigee proxies in this repository.

## 1. Format and tooling defaults

- **Prefer AFT YAML + `gcloud`:** Author new API and AI proxies as Apigee Feature Templates (`template.yaml` + `features/*.yaml`) deployed with `gcloud apigee apis import --from-template` and `gcloud apigee apis deploy --override`.
- **Keep justified exceptions explicit:** Use standard XML bundles only when AFT cannot express the asset cleanly (Shared Flows, JavaCallout JARs, or `HTTPProxyConnection.Properties` streaming settings not yet supported by `gcloud` AFT).
- **Use `apigeecli` only for control-plane CRUD missing in `gcloud`:** API Products (`--opgrp` / `--llmopgrp`), Developers, Apps, KVMs, TargetServers, Keystores, and Shared Flows. Prefer ADC token with user fallback (`gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token`).
- **BasePath convention (`EX-001`):** Every ProxyEndpoint `basePath` must match `/v<N>/samples/<sample-slug>`.
- **1-line compatibility disclaimer:** State `Works on Apigee X and Apigee Hybrid.` (or call out Apigee X only capabilities and minimum runtime versions) in one line near the top of each sample's `README.md`.

## 2. Known `gcloud` AFT compiler traps

Design around these verified `gcloud apigee apis import --from-template` constraints:

- **`defaultEndpoint` drops `postClientFlow`:** If a proxy needs `PostClientFlow` (for example, `MessageLogging`), define an explicit `endpoints:` list instead of `defaultEndpoint`.
- **Single-mode `Flow` (`Request` XOR `Response`) and unique flow names:** Never put both request and response steps in one flow block, and never reuse the same flow `name` across `Request` and `Response` modes (for example, do not declare two `PreFlow` entries). Use `PreFlow` (`mode: Request`) and `PostFlow` (`mode: Response`), or distinct flow names (`AFT-001`).
- **No `--parameters` flag:** When parameter defaults in `template.yaml` or `features/*.yaml` must be substituted at deploy time, copy files to a `mktemp -d` staging directory and substitute safely with `awk` (never mutate tracked repo files in place).
- **Avoid opaque multi-feature composition:** Keep samples as readable, self-contained functional references rather than deep multi-feature merge trees.

## 3. Shared Flows vs. AFT Features

Never blur organizational enforcement with proxy-local reuse:

- **Guaranteed org/env enforcement:** Use **Shared Flows + Flow Hooks** for non-bypassable SecOps guardrails and zero-redeploy fleet updates across proxies. Consolidate FlowHook steps aggressively to minimize Prometheus cardinality and avoid body-reading steps that disable streaming globally.
- **Proxy-local modularization and reuse:** Use **AFT templates and features** (coexisting with Shared Flows via `FlowCallout`) for proxy-local structure, atomic revisions, and clean rollbacks.

## 4. Custom code 5-rung decision ladder

Pick the lowest rung that cleanly solves the problem:

1. Out-of-the-box Apigee policies and `{propertyset.*}`.
2. `AssignMessage` with pre-compiled `MessageTemplate` functions (avoids Rhino JS on NIO threads).
3. Bounded or decoupled extensions (CEL Evaluator, `ExternalCallout` gRPC to Cloud Run, or Extension Processor).
4. Scoped Rhino JavaScript (`'use strict'` IIFE, cached `context.getVariable`, zero `.asJSON`/`.asXML`, `timeLimit <= 200` ms, `private.*` for secrets).
5. Thread-safe Java `BaseCallout` only when an external hop violates latency SLAs.

## 5. Mandatory runtime security and performance baselines

- **Loopback (`NoRoute`) proxies:** Always set `AssignTo` with `createNew: 'true'`, `transport: http`, and `type: response` on normal response `AssignMessage` policies so inbound request headers are never reflected back to callers.
- **Fail-closed auth:** Never set `continueOnError: 'true'` on `VerifyAPIKey`, `OAuthV2`, `VerifyJWT`, or `VerifyIAM` without an immediate explicit `RaiseFault` check.
- **Hardened headers and sanitized faults:** Add `X-Content-Type-Options: nosniff` (plus `Cache-Control: no-store` and `Pragma: no-cache` on token and fault responses), strip `Server` and `X-Powered-By`, and sanitize `DefaultFaultRule` payloads so backend stack traces never leak.
- **CORS:** Never combine `AllowOrigins: '*'` with `AllowCredentials: true`, and guard auth/validation policies with `request.verb != "OPTIONS"` when preflight is handled in the proxy.
- **Console deep links:** Every `deploy-*.sh` script should print clickable Cloud Console URLs for Apigee Debug (`.../apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT}`) and Develop (`/develop/${REV}`).
