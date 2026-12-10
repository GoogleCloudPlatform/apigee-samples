<!-- cspell:ignore propertyset -->
# Streaming Preservation, Cardinality, Caching, and Target Tuning

## 1. FlowHook Step Count and Prometheus Cardinality

Every policy step emits per-proxy, per-revision latency metrics. Adding 8 tiny policies to a Shared Flow attached to an environment Flow Hook multiplies time-series cardinality across every deployed proxy revision in that environment.

- Consolidate related header additions, removals, and variable assignments into one `AssignMessage` step.
- Guard optional Shared Flow steps with lightweight `<Condition>` expressions (checking cheap built-in variables like `request.verb` before regex matching) so unneeded policies are skipped immediately.

## 2. Streaming vs. Full Heap Buffering

- Reading `request.content` or `response.content` buffers the entire payload into JVM heap memory and disables streaming.
- For large uploads, downloads, or Server-Sent Events (SSE) LLM responses, keep global Flow Hooks strictly header/metadata-only and enable streaming properties (`request.streaming.enabled=true`, `response.streaming.enabled=true`) on the target connection.
- For SSE LLM streams, inspect chunks incrementally with native `EventFlow` policies (`SanitizeModelResponse`, `DataCapture`, `MessageLogging`) instead of buffering the complete stream.

## 3. Caching & Configuration Tier Hierarchy

Choose the fastest tier that fits the mutability of your data:

1. **Property Sets (`{propertyset.*}`):** Best for static, non-secret environment configuration (read in-memory with zero network hops).
2. **KVM with sensible `<ExpiryTimeInSecs>`:** Best for dynamic secrets (`private.*`) and runtime routing maps; avoid `ExpiryTimeInSecs=1` which causes constant cache churn.
3. **`ResponseCache` / `LookupCache`:** Best for repeatable upstream HTTP responses or expensive computed tokens (include all auth/tenant/query variance in `<CacheKey>` to prevent cross-tenant cache poisoning).

## 4. Target Transport Tuning

- Always set explicit `connect.timeout.millis` (for example, `5000` to `15000`) and `io.timeout.millis` matching backend SLAs so stalled upstreams cannot exhaust connection pools.
- Use `<LoadBalancer>` with `<TargetServer>` and `<HealthMonitor>` for multi-region or high-availability backends instead of hardcoding single URLs.
- Keep `MessageLogging` in `<PostClientFlow>` so logging runs asynchronously after the client response completes.
