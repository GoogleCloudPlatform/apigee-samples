<!-- cspell:ignore aftlint apihub defaultEndpoint postClientFlow propertyset -->
# Developer Experience

Guides for authoring declarative Apigee Feature Templates (AFT YAML), automating deployments with `gcloud` and Cloud Build, structuring Shared Flows alongside AFT features, choosing the right custom-code option, and validating proxies locally.

## Shared Flows vs. AFT Features

Use each mechanism where it fits best:

| Architectural Need | Recommended Mechanism | Key Benefits | Starting Sample |
| :--- | :--- | :--- | :--- |
| **Organization-wide enforcement** | **Shared Flows + Flow Hooks** | Non-bypassable security and governance guardrails across an entire environment, updatable centrally without redeploying individual proxies. | [`traffic-mirroring-sharedflow`](../samples/traffic-mirroring-sharedflow.md), [`deploy-apigee-sharedflow`](../samples/deploy-apigee-sharedflow.md) |
| **Proxy-local authoring & reuse** | **AFT YAML Templates & Features** (invoking Shared Flows via `FlowCallout` when needed) | Concise, readable YAML with atomic proxy revisions, predictable rollbacks, and direct `gcloud apigee` deployment. | [`deploy-apigee-proxy-yaml`](../samples/deploy-apigee-proxy-yaml.md), [`extract-variables`](../samples/extract-variables.md) |

## Custom Code Decision Ladder

Start with the highest-leverage built-in capability and move down only when a requirement demands custom logic:

1. **Out-of-the-box policies and Property Sets** (`{propertyset.*}`) for auth, quotas, caching, threat protection, and routing. See [`property-set`](../samples/property-set.md).
2. **`AssignMessage` with `MessageTemplate` functions** (`jsonPath`, `xpath`, `firstnonnull`, `sha256Hex`, `hmacSha256Hex`, `replaceAll`) for fast, allocation-free transformations. See [`extract-variables`](../samples/extract-variables.md) and [`composite-api`](../samples/composite-api.md).
3. **Decoupled or sandboxed extensions** (CEL Evaluator callout, `ExternalCallout` gRPC to Cloud Run, or Service Extensions) for complex expression logic or external microservices. See [`cel-evaluator`](../samples/cel-evaluator.md).
4. **Scoped Rhino JavaScript** (`'use strict'` IIFE, cached `context.getVariable` calls, `JSON.parse` instead of `.asJSON`, and `timeLimit <= 200` ms) for lightweight synchronous scripting. See [`monolith-to-microservices-based-on-paths`](../samples/monolith-to-microservices-based-on-paths.md).
5. **Thread-safe Java `BaseCallout`** when custom binary or cryptographic processing must run in-process for strict latency SLAs. See [`java-callout`](../samples/java-callout.md).

## Offline Static Validation (`aft_lint.py`)

Run the included Python linter before importing or deploying AFT YAML templates to catch flow, policy, security, and performance issues offline:

```bash
python3 tools/aft-lint/aft_lint.py --strict <sample-dir>
```

<!-- BEGIN TRACK CTA: dev-experience -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 19 Developer Experience samples</strong>
    <p>Filter by policy name, authoring format, or Apigee X and Apigee Hybrid support in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=dev-experience">Open Developer Experience in Sample Explorer</a>
</div>
<!-- END TRACK CTA: dev-experience -->
