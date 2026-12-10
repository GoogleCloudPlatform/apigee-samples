---
hide:
  - navigation
---

<!-- cspell:ignore aftlint apihub PostClientFlow -->
# <img src="img/Apigee-512-color.png" alt="Apigee Logo" width="40" style="vertical-align: middle; margin-right: 10px;" /> Apigee Samples

**Build, secure, and govern APIs, LLMs, and MCP tools with Apigee.**

Whether you are hardening enterprise APIs, managing LLM token budgets and safety, governing Model Context Protocol (MCP) tools, cataloging services across clouds, or automating delivery in CI/CD, Apigee gives platform, security, and application teams one control plane across the full API and AI lifecycle. Explore verified examples you can run in minutes, or pair them with **Apigee Agent Skills** so your coding assistant builds production-ready proxies with you.

<div class="apigee-hero-actions">
  <a class="apigee-btn-primary" href="samples/">Explore Samples</a>
  <a class="apigee-btn-secondary" href="getting-started/ai-quickstart/">AI-Assisted Quickstart</a>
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

## Explore by Focus Area

<div class="grid cards" markdown>

-   **Security & Zero-Trust**

    ---

    Protect APIs, private backends, and models with OAuth 2.0 scopes, external IdP JWTs, mutual TLS, Cloud DLP redaction, threat protection, Model Armor screening, and Advanced API Security.

    [Security Guide](lenses/security.md)

-   **Performance & AI Gateway**

    ---

    Control LLM latency, cost, and resilience with native token quotas, prompt limits, semantic caching, multi-provider routing, circuit breaking, SSE streaming, gRPC, WebSockets, and caching.

    [Performance & AI Guide](lenses/performance-ai.md)

-   **Developer Experience & CI/CD**

    ---

    Author declarative Apigee Feature Templates (YAML), automate deployments with `gcloud` and Cloud Build, structure Shared Flows alongside AFT, lint offline, and extend proxies with CEL or Java.

    [Developer Experience Guide](lenses/dev-experience.md)

-   **Discovery, MCP & Agentic**

    ---

    Govern MCP tool servers with per-tool quotas and automatic `tools/list` filtering, catalog REST/MCP/skills in API hub, connect AWS and Azure gateways, and install Apigee Agent Skills.

    [Discovery & Agentic Guide](lenses/discovery-agentic.md)

-   **Operations & Analytics**

    ---

    Stream asynchronous logs via `PostClientFlow`, capture SSE token telemetry, run shadow traffic mirroring Shared Flows, expose external load balancers, and monitor security posture.

    [Operations & Analytics Guide](lenses/operations-analytics.md)

-   **Ecosystem & Tooling**

    ---

    Compare `gcloud`, `apigeecli`, `apigee-go-gen`, and Terraform across infrastructure and runtime layers, with links to landing zones, cluster operations guides, and reference architectures.

    [Ecosystem & Tooling Guide](getting-started/ecosystem.md)

</div>

---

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

## How to Get Started

<div class="grid cards" markdown>

-   **1. Launch in Cloud Shell**

    ---

    Open any sample page in the [Sample Explorer](samples/index.md) and select **Open in Cloud Shell** for a guided browser walkthrough with `gcloud`, `curl`, and `jq` pre-installed.

-   **2. Build with Your AI Assistant**

    ---

    Describe the API, LLM, or MCP capability you need in Antigravity CLI, Gemini CLI, Claude Code, Cursor, or Codex. Your assistant discovers verified baselines and applies [Apigee Agent Skills](samples/apigee-agent-skills.md) automatically.

-   **3. Clone & Run Locally**

    ---

    Every sample is a self-contained directory (`env.sh`, declarative config, deployment, tests, and cleanup) on [GitHub](https://github.com/GoogleCloudPlatform/apigee-samples) ready to customize in your own workflow.

</div>
