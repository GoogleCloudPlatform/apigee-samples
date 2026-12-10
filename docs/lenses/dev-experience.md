<!-- cspell:ignore aftlint apihub defaultEndpoint llms postClientFlow propertyset -->
# Developer Experience Lens

Patterns for authoring clean Apigee Feature Templates (AFT YAML), automating deployments with `gcloud` and Cloud Build, deciding when to use Shared Flows vs. AFT, choosing the right custom-code rung, and verifying proxies without Node.js dependencies.

Agent index for this lens: [`llms-dev-experience.txt`](../llms-dev-experience.txt)

## Shared Flows vs. AFT Features

| Need | Use | Why |
| --- | --- | --- |
| **Guaranteed org/env enforcement** | **Shared Flows + Flow Hooks** | Non-bypassable SecOps guardrails and zero-redeploy hotfixes across hundreds of proxies. Consolidate steps aggressively to control Prometheus cardinality and preserve streaming. |
| **Proxy-local modularization & reuse** | **AFT Templates & Features** (with `FlowCallout` for shared flows) | Atomic revisions, pinned rollbacks, zero extra deployment units, and readable YAML. Avoid deep multi-feature AFT merge trees given current `gcloud` compiler limits. |

## Custom Code 5-Rung Decision Ladder

Choose the lowest rung that solves the requirement cleanly:

1. Out-of-the-box policies and `{propertyset.*}`.
2. `AssignMessage` plus built-in pre-compiled `MessageTemplate` functions.
3. Bounded or decoupled extensions (CEL Evaluator callout, `ExternalCallout` gRPC to Cloud Run, or Extension Processor).
4. Scoped Rhino JavaScript (`'use strict'` IIFE, cached `context.getVariable`, zero `.asJSON`/`.asXML`, `timeLimit <= 200` ms).
5. Thread-safe Java `BaseCallout` only when an external network hop violates latency SLAs.

## Zero-Node Local Validation (`aft_lint.py`)

Run the repository's zero-Node static checker before deploying AFT YAML templates:

```bash
python3 tools/aft-lint/aft_lint.py --strict <sample-dir>
```

## Active Samples

<!-- BEGIN GENERATED CATALOG: dev-experience -->
<!-- END GENERATED CATALOG: dev-experience -->
