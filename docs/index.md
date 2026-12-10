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

## Three Ways to Start

<div class="grid cards" markdown>

-   **1. Try in Cloud Shell (Zero Setup)**

    ---

    Pick any capability in the Sample Explorer and click **Open in Cloud Shell** to launch an interactive, step-by-step walkthrough in your browser with `gcloud`, `curl`, and `jq` pre-installed.

    [Open Sample Explorer](samples/index.md)

-   **2. Build Custom Proxies with AI**

    ---

    Describe the API or AI Gateway behavior you need in plain language using Antigravity CLI, Gemini CLI, Claude Code, Cursor, or Codex. Your assistant discovers verified samples and applies Apigee Agent Skills automatically.

    [AI-Assisted Quickstart](getting-started/ai-quickstart.md)

-   **3. Clone & Customize Locally**

    ---

    Every sample is a self-contained directory with declarative config, `env.sh`, deployment, tests, and cleanup scripts so you can inspect, adapt, and tear down resources cleanly.

    [Browse on GitHub](https://github.com/GoogleCloudPlatform/apigee-samples)

</div>

## Modern Apigee at a Glance

Modern samples author proxies as concise, declarative **Apigee Feature Templates** (YAML) and deploy natively with `gcloud apigee`, without proprietary build tools or verbose boilerplate:

=== "Declarative Proxy (template.yaml)"

    ```yaml
    gateway: apigee
    schemaVersion: 1.0.0
    name: my-api-proxy
    type: template
    features:
      - features/rate-limiting.yaml
    endpoints:
      - name: default
        basePath: /v1/orders
        routes:
          - name: default
            target: orders-backend
    ```

=== "Deploy with gcloud"

    ```bash
    # Import a declarative AFT YAML template directly into Apigee
    gcloud apigee apis import my-api-proxy \
      --from-template=template.yaml \
      --organization="$PROJECT"

    # Deploy the imported revision to an environment
    gcloud apigee apis deploy 1 \
      --api=my-api-proxy \
      --environment="$APIGEE_ENV" \
      --organization="$PROJECT" \
      --override
    ```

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
