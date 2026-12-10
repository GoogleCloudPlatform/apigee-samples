---
hide:
  - navigation
---

<!-- cspell:ignore aftlint apihub PostClientFlow -->
# <img src="img/Apigee-512-color.png" alt="Apigee Logo" width="40" style="vertical-align: middle; margin-right: 10px;" /> Apigee Samples

**Build, secure, and govern APIs and AI agents with Google Cloud Apigee.**

Explore ready-to-run configuration examples covering API security, AI Gateway and LLM governance, Model Context Protocol (MCP) tool controls, API hub discovery, and CI/CD automation. Deploy any pattern to your environment in minutes, or pair these verified baselines with **Apigee Agent Skills** to build custom proxies with your AI coding assistant.

<div class="apigee-hero-actions">
  <a class="apigee-btn-primary" href="samples/">Browse Sample Explorer</a>
  <a class="apigee-btn-secondary" href="getting-started/ai-quickstart/">AI-Assisted Quickstart</a>
  <a class="apigee-btn-secondary" href="samples/apigee-agent-skills/">Apigee Agent Skills</a>
</div>

<div class="apigee-stats-grid">
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">52</div>
    <div class="apigee-stat-label">Ready-to-run samples</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">33</div>
    <div class="apigee-stat-label">AFT YAML templates</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">7</div>
    <div class="apigee-stat-label">Portable Agent Skills</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">5</div>
    <div class="apigee-stat-label">Practitioner guides</div>
  </div>
</div>

---

## What You Can Build Here

<div class="grid cards" markdown>

-   **1. API Security & Zero-Trust Controls**

    ---

    Protect APIs and private backends with OAuth 2.0 scopes, external IdP JWT validation, mutual TLS, Cloud DLP redaction, threat protection, Model Armor screening, and Advanced API Security posture scoring.

-   **2. AI Gateway & MCP Governance**

    ---

    Manage LLM and agent traffic with native token quotas, prompt token limits, Vertex AI semantic caching, multi-provider routing, circuit breaking, SSE streaming guardrails, and per-tool MCP access controls.

-   **3. Declarative Proxies & CI/CD**

    ---

    Author readable Apigee Feature Templates (`template.yaml` + `features/*.yaml`), deploy natively with `gcloud apigee` and Cloud Build, validate proxies offline, and extend Apigee with CEL or Java callouts.

-   **4. API hub Discovery & AI-Assisted Authoring**

    ---

    Catalog REST APIs, MCP tool servers, and agent skills in Apigee API hub, connect AWS and Azure gateways, and equip coding assistants with portable `agentskills.io` Apigee skills.

</div>

---

## Try a Sample in 3 Steps

Every sample is self-contained and runs with `gcloud`, `curl`, and `jq` (all pre-installed in Google Cloud Shell):

```bash
# 1. Clone the repository and open a sample
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/spike-arrest

# 2. Configure your project, environment, and hostname
source ./env.sh

# 3. Deploy and test
./deploy-spike-arrest.sh
```

Clean up deployed resources anytime with `./clean-up-spike-arrest.sh`.

---

## Explore by Practitioner Guide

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

    Tooling recommendations and links to Terraform landing zones, cluster operations guides, and full AI Gateway architectures.

    [Explore Ecosystem](getting-started/ecosystem.md)

</div>
