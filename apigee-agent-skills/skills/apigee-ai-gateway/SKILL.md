---
name: apigee-ai-gateway
description: Designs and hardens Apigee AI Gateway and MCP proxies using native LLM/MCP proxy modes, Model Armor prompt/response sanitization, SSE EventFlow, semantic caching, and token quotas.
---

<!-- cspell:ignore apihub ContinuousScan ErrorEvent KeepAlive llmopgrp otel otlp postClientFlow -->

# Apigee AI Gateway and MCP Proxy Engineering

Use this skill when building or reviewing Apigee proxies that govern Large Language Models (LLMs), streaming Server-Sent Events (SSE), or Model Context Protocol (MCP) servers.

## 1. Prefer Native Policies Over Legacy v1 Callouts

Always use Apigee's native v2 AI policies instead of hand-crafted `ServiceCallout` or JavaScript wrappers:

- **Prompt & response safety:** `SanitizeUserPrompt` and `SanitizeModelResponse` (backed by Model Armor templates) instead of manual REST `ServiceCallout` calls.
- **Semantic caching:** `SemanticCacheLookup` and `SemanticCachePopulate` (backed by Vertex AI Vector Search) instead of custom embedding scripts.
- **Token governance:** `PromptTokenLimit` (context-window and prompt spike protection) and API Product LLM token quotas (`LLMTokenQuota` / `--llmopgrp` with optional per-user `Identifier`).
- **Native protocol modes:** Use `ProxyOperationMode=MCP` (`ParsePayload` + `payloadOperationGroup` per-tool RBAC) for MCP servers and `ProxyOperationMode=LLM` (`LLMResponse` provider-native error formatting) for LLM endpoints.

## 2. Streaming SSE and Multi-Region Resilience

1. **Preserve SSE streaming:** Do not read full response bodies in global Flow Hooks. Use `EventFlow` policies (`SanitizeModelResponse` continuous scanning, `DataCapture`, `MessageLogging`) so tokens stream incrementally without full-response buffering.
2. **Prevent region/model SSRF:** Always regex-validate dynamic `region` (`^[a-z][a-z0-9-]{1,31}$`) and `model_id` (`^[a-zA-Z0-9._-]+:[a-zA-Z]+$`) path parameters before interpolating them into Vertex AI target URLs.
3. **Failover & circuit breaking:** Protect primary Vertex AI regions with rolling-window quota circuit breaking and automatic secondary-region failover, logging prompt and candidate segments asynchronously in `PostClientFlow` (using explicit `endpoints:` in AFT YAML).

## 3. Apigee X vs. Apigee Hybrid Compatibility

Check target runtime support before recommending or generating AI Gateway policies:

- **Apigee X & Hybrid 1.14+:** `SanitizeUserPrompt`, `SanitizeModelResponse`, `SemanticCacheLookup`, `SemanticCachePopulate`, `LLMTokenQuota`.
- **Apigee X & Hybrid 1.15+:** `EventFlow` SSE streaming security and logging, and OpenTelemetry (`OTLP` + `OTEL` span semantics) distributed tracing.
- **Apigee X & Hybrid 1.17+ (verify Hybrid release notes for exact patch):** `ProxyOperationMode=LLM`, `SanitizeModelResponse` `<ContinuousScan>true</ContinuousScan>`, SSE `KeepAlive`/`ErrorEvent`, and MCP `server/discover`.

## 4. Policy Details Reference

Read [references/mcp-and-llm-policies.md](references/mcp-and-llm-policies.md) for MCP `ParsePayload` / per-tool RBAC patterns, `PromptTokenLimit`, and Model Armor tool-call scanning.
