---
title: Overview
hide:
  - navigation
---

<!-- cspell:ignore aftlint apihub PostClientFlow -->
# <img src="img/Apigee-512-color.png" alt="Apigee Logo" width="40" style="vertical-align: middle; margin-right: 10px;" /> Apigee Samples

**GoogleCloudPlatform/apigee-samples** is a collection of self-contained, runnable configuration samples for **Apigee X** and **Apigee Hybrid**.

Each sample demonstrates a focused API management or AI Gateway capability that you can deploy, trace in the Apigee Debug UI, verify with an automated smoke test, and tear down in minutes.

<div class="apigee-hero-actions">
  <a class="apigee-btn-primary" href="samples/">Browse Sample Explorer</a>
  <a class="apigee-btn-secondary" href="getting-started/ai-quickstart/">AI-Assisted Quickstart</a>
  <a class="apigee-btn-secondary" href="samples/apigee-agent-skills/">Apigee Agent Skills</a>
</div>

<div class="apigee-stats-grid">
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">52</div>
    <div class="apigee-stat-label">Active runnable samples</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">33</div>
    <div class="apigee-stat-label">AFT YAML templates</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">7</div>
    <div class="apigee-stat-label">Installable Apigee Agent Skills</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">5</div>
    <div class="apigee-stat-label">Practitioner tracks</div>
  </div>
</div>

---

## Run Your First Sample in 3 Steps

Every sample follows the same self-contained workflow using `gcloud`, `curl`, and `jq` (all pre-installed in Google Cloud Shell):

```bash
# 1. Clone the repository and open a sample
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/spike-arrest

# 2. Configure your Apigee project, environment, and hostname
source ./env.sh

# 3. Deploy, run smoke tests, and inspect live traces
./deploy-spike-arrest.sh
```

When you are finished experimenting, run `./clean-up-spike-arrest.sh` to remove every deployed resource cleanly.

---

## What You Can Build Here

<div class="grid cards" markdown>

-   **1. API Security & Zero-Trust Controls**

    ---

    Test OAuth 2.0 client credentials and scopes, external IdP JWT validation, mutual TLS, Cloud DLP redaction, threat protection, Model Armor prompt/response screening, and Advanced API Security Risk Assessment v2.

-   **2. AI Gateway & MCP Governance**

    ---

    Deploy native LLM proxy modes (`ProxyOperationMode=LLM`), `PromptTokenLimit`, per-user `LLMTokenQuota`, Vertex AI semantic caching, multi-provider routing, circuit breaking, SSE streaming, and per-tool MCP governance.

-   **3. Declarative AFT YAML & CI/CD**

    ---

    Author readable Apigee Feature Templates (`template.yaml` + `features/*.yaml`), deploy natively with `gcloud apigee` and Cloud Build, validate proxies offline with `aft_lint.py`, and extend Apigee with CEL or Java callouts.

-   **4. API hub Discovery & Agent Skills**

    ---

    Catalog REST APIs, MCP tool servers, and agentic skills in Apigee API hub, connect AWS and Azure gateways with on-ramp plugins, and install portable `agentskills.io` Apigee skills into your coding assistant.

</div>

---

## Explore by Practitioner Track

<div class="grid cards" markdown>

-   **Security**

    ---

    Authentication, authorization, threat protection, CORS, DLP, Model Armor, mTLS, and Advanced API Security.

    [Explore Security](lenses/security.md)

-   **Performance & AI**

    ---

    LLM quotas, prompt token limits, semantic caching, routing, circuit breaking, SSE streaming, gRPC, WebSockets, and caching.

    [Explore Performance & AI](lenses/performance-ai.md)

-   **Developer Experience**

    ---

    AFT YAML authoring, Cloud Build CI/CD, Shared Flows vs. AFT guidance, custom code patterns, and offline linting.

    [Explore Developer Experience](lenses/dev-experience.md)

-   **Discovery & Agentic**

    ---

    MCP governance, API hub cataloging, developer portals, multi-gateway plugins, Vertex AI agents, and Apigee Agent Skills.

    [Explore Discovery & Agentic](lenses/discovery-agentic.md)

-   **Operations & Analytics**

    ---

    `PostClientFlow` Cloud Logging, SSE token logging, traffic mirroring Shared Flows, monitoring conditions, and load balancing.

    [Explore Operations & Analytics](lenses/operations-analytics.md)

-   **Ecosystem & Companion Repos**

    ---

    Tooling recommendations and links to Terraform landing zones, Apigee Hybrid cluster guides, and full AI Gateway architectures.

    [Explore Ecosystem](getting-started/ecosystem.md)

</div>

---

## Apigee X and Apigee Hybrid Compatibility

Most proxy samples run identically on **Apigee X** and **Apigee Hybrid**. Each sample page and the [Sample Explorer](samples/index.md) call out whenever a capability is specific to Apigee X or requires a minimum Apigee Hybrid runtime version.
