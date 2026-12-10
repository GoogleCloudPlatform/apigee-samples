<!-- cspell:ignore agy aftlint apihub guardrails llms PostClientFlow -->
# <img src="img/Apigee-512-color.png" alt="Apigee Logo" width="40" style="vertical-align: middle; margin-right: 10px;" /> Apigee Samples

**GoogleCloudPlatform/apigee-samples** is the official collection of **5-minute, live-verified functional references** for Google Cloud Apigee X and Apigee Hybrid, engineered for both human practitioners and AI coding agents.

Each sample isolates a single API management or AI Gateway capability with declarative Apigee Feature Templates (AFT) YAML, zero-Node.js verification scripts, explicit platform compatibility notes, and one-command cleanup.

<div class="apigee-hero-actions">
  <a class="apigee-btn-primary" href="getting-started/catalog/">Browse Sample Explorer</a>
  <a class="apigee-btn-secondary" href="getting-started/ai-quickstart/">AI-Assisted Quickstart</a>
  <a class="apigee-btn-secondary" href="lenses/discovery-agentic/">Customer Agent Skills</a>
</div>

<div class="apigee-stats-grid">
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">52</div>
    <div class="apigee-stat-label">Active functional references</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">33</div>
    <div class="apigee-stat-label">AFT YAML templates linted</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">7</div>
    <div class="apigee-stat-label">Portable Apigee Agent Skills</div>
  </div>
  <div class="apigee-stat-card">
    <div class="apigee-stat-value">5</div>
    <div class="apigee-stat-label">Practitioner Lenses</div>
  </div>
</div>

---

## Core Design Principles

<div class="grid cards" markdown>

-   **1. 5-Minute Live-Verified Functional References**

    ---

    Every sample proves one capability cleanly (for example, `VerifyAPIKey` + per-tool MCP quotas, `PromptTokenLimit`, or Risk Assessment v2) with automated deploy, smoke tests, Cloud Console Debug links, and idempotent cleanup.

-   **2. Declarative AFT YAML & Zero-Node Verification**

    ---

    Modern API and AI proxies use Apigee Feature Templates (`template.yaml` + `features/*.yaml`) deployed natively with `gcloud apigee` and checked offline by Python `aft_lint.py` without heavy Node.js test dependencies.

-   **3. Dual-Audience: Humans & AI Coding Agents**

    ---

    Humans browse by Practitioner Lens or filter interactively in the Sample Explorer. Coding agents read `llms.txt`, `AGENTS.md`, and portable `apigee-agent-skills/` to synthesize clean, bespoke proxies from verified references.

-   **4. Explicit Apigee X & Hybrid Portability**

    ---

    Proxy samples stay lightweight and free of cluster or Helm ops. Every sample includes a 1-line compatibility note in its `README.md` and `metadata.yaml` distinguishing Apigee X vs. Apigee Hybrid support and minimum versions.

</div>

---

## Choose Your Practitioner Lens

<div class="grid cards" markdown>

-   **Security**

    ---

    OAuth 2.0 client credentials and scopes, external IdP JWTs, CORS, DLP, threat protection, Model Armor, mTLS, and Advanced API Security Risk Assessment v2 & Actions.

    [Open Security Lens](lenses/security.md)

-   **Performance & AI**

    ---

    Native LLM `ProxyOperationMode`, `PromptTokenLimit`, per-user `LLMTokenQuota`, semantic caching, multi-provider routing, circuit breaking, SSE streaming, spike arrest, and caching.

    [Open Performance & AI Lens](lenses/performance-ai.md)

-   **Developer Experience**

    ---

    AFT YAML + `gcloud` authoring, Cloud Build CI/CD, Java and CEL callouts, Shared Flows vs. AFT enforcement boundaries, and offline zero-Node linting (`aft_lint.py`).

    [Open Developer Experience Lens](lenses/dev-experience.md)

-   **Discovery & Agentic**

    ---

    MCP proxy governance, API hub MCP tool and agentic skills registry, developer portals, AWS/Azure on-ramp plugins, Vertex AI agents, and portable `apigee-agent-skills/`.

    [Open Discovery & Agentic Lens](lenses/discovery-agentic.md)

-   **Operations & Analytics**

    ---

    `PostClientFlow` Cloud Logging, SSE logging, traffic mirroring Shared Flows, Advanced API Security monitoring conditions, and external load balancer exposure.

    [Open Operations & Analytics Lens](lenses/operations-analytics.md)

-   **Ecosystem & External Solutions**

    ---

    Golden Path tooling guidance and direct links to Terraform landing zones, Apigee Hybrid Helm cluster operations, and full multi-service AI Gateway architectures.

    [Open Ecosystem Guide](getting-started/ecosystem.md)

</div>

---

## Machine-Readable Indexes for AI Agents

Every active sample is generated automatically from its verified `metadata.yaml` (deprecated v1 samples are excluded from default agent recommendations):

| Artifact | Purpose | Link |
| :--- | :--- | :--- |
| **Summary Index** | Concise directory of all 52 active references and per-lens feeds | [`llms.txt`](llms.txt) |
| **Complete Catalog Dump** | Full active reference catalog with policies, compatibility notes, and scripts | [`llms-full.txt`](llms-full.txt) |
| **Structured JSON** | Machine-readable JSON schema backing the interactive Sample Explorer | [`assets/catalog.json`](assets/catalog.json) |
| **Per-Lens Feeds** | Focused context slices for targeted agent sessions | [`llms-security.txt`](llms-security.txt), [`llms-performance-ai.txt`](llms-performance-ai.txt), [`llms-dev-experience.txt`](llms-dev-experience.txt), [`llms-discovery-agentic.txt`](llms-discovery-agentic.txt), [`llms-operations-analytics.txt`](llms-operations-analytics.txt) |
