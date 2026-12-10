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
    <div class="apigee-stat-value">53</div>
    <div class="apigee-stat-label">Ready-to-run samples</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">34</div>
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

-   **Security**

    ---

    Protect APIs, private backends, and models with OAuth 2.0 scopes, external IdP JWTs, mutual TLS, Cloud DLP redaction, threat protection, Model Armor screening, and Advanced API Security.

    [Security Guide](lenses/security.md)

-   **AI Gateway & Agents**

    ---

    Govern LLMs and AI agents with native token quotas, prompt burst limits, Model Armor screening, Vertex AI semantic caching, multi-provider routing, SSE guardrails, and MCP tool policies.

    [AI Gateway & Agents Guide](lenses/ai-gateway.md)

-   **API Hub & Discovery**

    ---

    Centralize REST, MCP, and skill catalogs in API hub, publish developer portals for consumer discovery, register MCP tool schemas for agents, and sync gateways from AWS and Azure.

    [API Hub & Discovery Guide](lenses/api-hub-discovery.md)

-   **Developer Experience**

    ---

    Author declarative Apigee Feature Templates (YAML), automate deployments with `gcloud` and Cloud Build, structure Shared Flows alongside AFT, lint offline, and install Apigee Agent Skills.

    [Developer Experience Guide](lenses/dev-experience.md)

-   **Performance & Operations**

    ---

    Optimize throughput and reliability with caching, spike arrest, gRPC, WebSockets, OpenTelemetry Cloud Trace, asynchronous `PostClientFlow` logging, SSE telemetry, shadow traffic mirroring, and posture monitoring.

    [Performance & Operations Guide](lenses/performance-operations.md)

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

    Every sample is a self-contained directory on [GitHub](https://github.com/GoogleCloudPlatform/apigee-samples) ready to clone, customize, and run in your own workflow.

</div>
