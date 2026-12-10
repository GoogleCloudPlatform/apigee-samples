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
| Sample | Format | Platform | Summary |
| --- | --- | --- | --- |
| [`apigee-agent-skills`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apigee-agent-skills) | `agent-skills` | Apigee X & Hybrid | Self-contained pack of 7 progressive-disclosure agentskills.io proxy skills (AFT authoring, deploy/ops, security, performance, AI Gateway, API hub, and skill-based proxy review with aft_lint.py). |
| [`apihub-mcp-and-skills-registry`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-mcp-and-skills-registry) | `cli-script` | Apigee X & Hybrid | Registers MCP tool servers (mcp-api) and agentic skill manifests in Apigee API hub with custom agentic taxonomy attributes and discovery search. |
| [`apihub-portal-publish`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-portal-publish) | `xml-proxy` | Apigee X & Hybrid | Onboards an unmanaged API into Apigee API hub, deploys a managed proxy, and publishes docs to an Apigee Integrated Developer Portal. |
| [`apiproduct-operations`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apiproduct-operations) | `aft-yaml` | Apigee X & Hybrid | Enforces fine-grained path, HTTP method, and quota rules using Apigee API Product Operations and OAuth 2.0. |
| [`cel-evaluator`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cel-evaluator) | `java-callout` | Apigee X & Hybrid | Evaluates Common Expression Language (CEL) expressions safely inside an API proxy using a reusable Java Callout. |
| [`cloud-functions`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cloud-functions) | `aft-yaml` | Apigee X & Hybrid | Routes API requests securely to a private Cloud Functions HTTP trigger using Apigee GoogleIDToken authentication. |
| [`cloud-run`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/cloud-run) | `aft-yaml` | Apigee X & Hybrid | Authenticates Apigee outbound traffic to a private Cloud Run service with GoogleIDToken and strict TLS. |
| [`composite-api`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/composite-api) | `aft-yaml` | Apigee X & Hybrid | Aggregates responses from multiple upstream services into a single JSON response using ServiceCallout and AssignMessage. |
| [`deploy-apigee-config`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/deploy-apigee-config) | `cicd-config` | Apigee X & Hybrid | Legacy CI/CD example deploying Apigee configuration entities using apigee-config-maven-plugin and Cloud Build. |
| [`deploy-apigee-proxy-yaml`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/deploy-apigee-proxy-yaml) | `aft-yaml` | Apigee X & Hybrid | Zero-Node CI/CD pipeline importing and deploying an Apigee Feature Template (YAML) proxy with gcloud and Cloud Build. |
| [`deploy-apigee-sharedflow`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/deploy-apigee-sharedflow) | `xml-sharedflow` | Apigee X & Hybrid | CI/CD example deploying an Apigee Shared Flow bundle with apigee-deploy-maven-plugin and Cloud Build. |
| [`extract-variables`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/extract-variables) | `aft-yaml` | Apigee X & Hybrid | Extracts query, header, and JSON fields with ExtractVariables and transforms responses with AssignMessage. |
| [`grpc`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/grpc) | `xml-proxy` | Apigee X & Hybrid | Proxies native HTTP/2 gRPC traffic securely through Apigee to a gRPC service running on Cloud Run. |
| [`grpc-web`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/grpc-web) | `xml-proxy` | Apigee X & Hybrid | Exposes a browser-compatible gRPC-Web service hosted on Cloud Run through an Apigee API proxy. |
| [`java-callout`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/java-callout) | `java-callout` | Apigee X & Hybrid | Compiles and executes a custom Java BaseCallout inside an Apigee proxy using Maven and zero-Node smoke tests. |
| [`monolith-to-microservices-based-on-paths`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/monolith-to-microservices-based-on-paths) | `aft-yaml` | Apigee X & Hybrid | Dynamically routes API paths between a legacy monolith and migrated microservices using a KVM-driven facade. |
| [`property-set`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/property-set) | `aft-yaml` | Apigee X & Hybrid | Reads externalized configuration key-value pairs from Apigee Property Sets using MessageTemplate expressions. |
| [`traffic-mirroring-sharedflow`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/traffic-mirroring-sharedflow) | `xml-sharedflow` | Apigee X & Hybrid | Mirrors live API traffic asynchronously to a shadow backend via a reusable Shared Flow without impacting client latency. |
| [`websockets`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/websockets) | `xml-proxy` | Apigee X & Hybrid | Proxies full-duplex WebSocket connections securely through Apigee to an echo server on Cloud Run. |
<!-- END GENERATED CATALOG: dev-experience -->
