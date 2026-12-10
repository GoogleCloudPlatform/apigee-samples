---
name: apigee-performance-engineering
description: Designs high-throughput, low-latency, zero-waste Apigee proxies, Shared Flows, JavaScript, and Java callouts optimizing NIO threading, Prometheus cardinality, streaming, MessageTemplates, Rhino JS, and Java BaseCallout.
---

<!-- cspell:ignore propertyset -->

# Apigee Performance Engineering

Apply these engineering rules to keep Apigee proxies low-latency, heap-efficient, and safe under high concurrency.

## 1. Custom Code 5-Rung Decision Ladder

Always pick the lowest rung that solves the requirement cleanly:

1. **Out-of-the-box policies & `{propertyset.*}`** (native compiled Java execution, zero scripting overhead).
2. **`AssignMessage` + pre-compiled `MessageTemplate` functions** (replaces 70 to 80% of legacy JS transforms directly without touching Rhino).
3. **Bounded or decoupled extensions** (reusable CEL Evaluator callout, `ExternalCallout` gRPC to Cloud Run, or Extension Processor).
4. **Scoped Rhino JavaScript** (`'use strict'` IIFE, cached `context.getVariable`, zero `.asJSON`/`.asXML`, `timeLimit <= 200` ms, zero synchronous `httpClient` waits).
5. **Thread-safe Java `BaseCallout`** only when an external network hop violates strict sub-millisecond latency SLAs.

## 2. Core Runtime Performance Rules

1. **Minimize step count in Flow Hooks and Shared Flows:** Every policy step attached to a Flow Hook multiplies runtime telemetry cardinality across `(Proxies * Revisions)`. Consolidate header and variable mutations into a single `AssignMessage` step instead of chaining 4 to 5 micro-policies.
2. **Preserve streaming on large payloads and SSE:** Any policy that reads `request.content` or `response.content` (especially in a global Flow Hook) forces full heap buffering and disables Envoy/runtime streaming. Enable `request.streaming.enabled` / `response.streaming.enabled` on targets where streaming is required, and never read full bodies in global Flow Hooks.
3. **Eliminate Rhino JS `.asJSON` and `.asXML`:** Calling `.asJSON`/`.asXML` triggers expensive DOM/object conversions and GC churn. Read `context.getVariable('request.content')` once into a local variable and parse with `JSON.parse` only when truly needed.
4. **Never block Rhino JS on `httpClient` + `exchange.waitForComplete()`:** Blocking worker threads starves the Message Processor pool under load. Use `ServiceCallout` or `ExternalCallout` instead.
5. **Use `PostClientFlow` for non-blocking logging:** Run `MessageLogging` in `PostClientFlow` so logging executes after the response has already been returned to the client.
6. **Respect `substring()` clamping/quoting behavior in `MessageTemplate`:** Always quote literal string arguments carefully and validate indices/lengths when slicing variables in `MessageTemplate` expressions.
7. **Tune target transport cleanly:** Configure explicit `connect.timeout.millis` and `io.timeout.millis` on `HTTPTargetConnection`, and tune `success.codes` only when specific 4xx codes should flow as non-fault responses rather than tripping target fault handling.
8. **Respect Apigee X's Java security sandbox:** Ask whether the target is Apigee X or Apigee Hybrid before writing Java callouts; avoid reflection, filesystem writes, or raw socket creation blocked by Apigee X's security manager.

## 3. Deep-Dive References (Load When Needed)

- [MessageTemplate Chaining and High-Performance Rhino JS Rules](references/message-templates-and-rhino.md)
- [Streaming Preservation, FlowHook Cardinality, Caching Tiers, and Target Tuning](references/streaming-and-cardinality.md)
