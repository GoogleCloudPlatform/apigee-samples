---
hide:
  - navigation
---

<!-- cspell:ignore agentskills agy aftlint apihub batchCompute guardrails mcpTool PostClientFlow -->
# AI-Assisted Quickstart

Use your preferred AI coding assistant in Google Cloud Shell or your local IDE to go beyond running individual examples: describe the API or AI Gateway capabilities you need in plain language, and let your assistant draw from live-verified **functional references** and portable **Apigee Agent Skills** to build, harden, migrate, and test custom Apigee proxies.

## How Functional References and Skills Work Together

Rather than forcing every proxy into rigid composable templates, this repository pairs two complementary building blocks:

- **Live-verified functional references ([Sample Explorer](../samples/index.md)):** Each sample isolates one Apigee capability (such as OAuth 2.0 client credentials and scopes, prompt token limits, MCP tool governance, or asynchronous Cloud Logging) with working configuration, API Product definitions, and runnable tests.
- **Portable Apigee Agent Skills ([`apigee-agent-skills`](../samples/apigee-agent-skills.md)):** 7 `agentskills.io` skills encoding Apigee runtime security, performance, AFT YAML conventions, AI Gateway and MCP patterns, API hub workflows, and offline linting (`aft_lint.py`).

You do not need to memorize sample folder names or policy XML syntax. When you ask your coding assistant for a capability in plain language, it uses `AGENTS.md`, the catalog metadata, and the Apigee Agent Skills to locate the relevant reference samples, apply security and performance best practices, validate locally, and generate runnable deployment and test scripts.

## 1. Open in Cloud Shell

Launch Google Cloud Shell with the repository pre-cloned and ready for interactive exploration:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://shell.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_open_in_editor=README.md&cloudshell_print=.agents/cloudshell-quickstart.txt)

## 2. Start Your Coding Assistant

The repository includes `AGENTS.md`, `GEMINI.md`, and `.agents/` rules so supported assistants automatically discover the catalog, skills, and validation commands.

=== "Antigravity CLI (Pre-installed in Cloud Shell)"

    Antigravity CLI (`agy`) is pre-installed in Google Cloud Shell.

    ```bash
    cd apigee-samples
    agy
    ```

    Example prompt:

    ```text
    Build a declarative Apigee proxy for my Vertex AI chat endpoint that authenticates callers
    with OAuth 2.0 client credentials and an "ai:chat" scope, enforces prompt burst protection
    and per-user token limits with OpenAI-formatted error responses, keeps organization-wide
    security checks in a Shared Flow, and logs token usage asynchronously to Cloud Logging.
    Validate the proxy locally and include deployment, test, and cleanup scripts.
    ```

=== "Gemini CLI"

    Gemini CLI (`gemini`) is pre-installed in Cloud Shell and reads `GEMINI.md` and `.agents/skills/` automatically.

    ```bash
    cd apigee-samples
    gemini
    ```

    Example prompt:

    ```text
    Help me expose our internal inventory MCP server through Apigee with separate read-only
    and admin API Product tiers, automatic tools/list filtering, independent per-tool rate
    limits, and an Apigee API hub registration script with MCP tool schemas. Validate the
    proxy configuration locally before deploying to my dev environment.
    ```

=== "Claude Code"

    ```bash
    cd apigee-samples
    claude
    ```

    Example prompt:

    ```text
    Audit my existing Apigee proxy in ./my-proxy for runtime security and performance issues
    (including Content-Type bypasses, fault header leaks, and slow JavaScript policies),
    patch what you find without breaking existing routes, and verify everything locally.
    ```

=== "Cursor"

    Open the cloned `apigee-samples` directory in Cursor. Cursor discovers `AGENTS.md` and `.agents/rules/` automatically in chat and composer sessions.

    Describe the API security, AI Gateway, MCP, or migration outcome you want in Composer, and Cursor will locate matching reference samples and Apigee Agent Skills automatically.

=== "Codex"

    ```bash
    cd apigee-samples
    codex
    ```

    Codex reads `AGENTS.md` automatically. Describe your target proxy requirements in plain language and ask Codex to validate generated templates with `python3 tools/aft-lint/aft_lint.py --strict`.

## 3. Example Prompts by Practitioner Goal

Adapt these natural-language prompts to your own Apigee organization, backends, and security requirements:

=== "AI Gateway Synthesis"

    **Goal:** Combine OAuth 2.0 scopes, Model Armor screening, token budgets, and asynchronous telemetry into one bespoke proxy.

    ```text
    Author a declarative Apigee YAML proxy targeting Vertex AI that:
    1. Authenticates callers with OAuth 2.0 client credentials and requires the "llm:invoke" scope.
    2. Screens inbound prompts and model responses with Model Armor.
    3. Enforces a 500-token prompt burst limit and a per-user token quota keyed on x-user-id,
       returning OpenAI-compatible JSON errors on 401 and 429 responses.
    4. Writes structured latency and token counts asynchronously to Google Cloud Logging.
    Keep organization-wide baseline security guardrails in a Shared Flow, validate the proxy
    offline, and generate deployment, verification test, and cleanup scripts.
    ```

=== "MCP Governance & API hub"

    **Goal:** Front an internal MCP tool server with tiered access control and publish it for agent discovery.

    ```text
    Help me govern our internal billing MCP server behind Apigee and register it in API hub:
    1. Parse JSON-RPC 2.0 MCP tool invocations at the proxy layer.
    2. Configure two API Product tiers: an analyst tier limited to read-only tools at 20 req/min,
       and a finance-admin tier that adds the refund tool at 2 req/min, filtering unauthorized
       tools out of tools/list automatically.
    3. Register the MCP server and its tool schemas (including readOnly and destructive safety
       annotations) in Apigee API hub for discovery.
    Validate the proxy configuration locally and include end-to-end verification tests.
    ```

=== "Security Audit & Hardening"

    **Goal:** Review an existing proxy against Apigee runtime security and Advanced API Security baselines.

    ```text
    Audit my Apigee proxy in ./my-proxy for security and performance issues:
    1. Run offline static checks and review the flows for Content-Type bypasses, JSON
       duplicate-key differentials, unchecked dynamic target URLs, and error header leaks.
    2. Patch the findings cleanly without breaking existing basePaths or API contracts.
    3. Create a custom Advanced API Security Risk Assessment v2 profile and scoring script
       so I can evaluate the hardened proxy in my dev environment.
    ```

=== "Legacy XML to AFT YAML Migration"

    **Goal:** Modernize an existing XML proxy bundle and Maven pipeline to AFT YAML and `gcloud`.

    ```text
    Migrate my legacy XML proxy in ./legacy-proxy to declarative Apigee Feature Templates
    (YAML) while preserving its existing basePath, routes, and API Product contract:
    1. Replace custom JavaScript payload extraction with native policies or MessageTemplates
       where possible, and keep any Shared Flow dependencies invoked cleanly.
    2. Generate a Cloud Build CI/CD pipeline using native gcloud apigee import and deploy
       commands along with bash curl/jq verification tests.
    3. Validate the migrated template offline before deployment.
    ```

=== "Explore an Existing Pattern"

    **Goal:** Try out any capability in this repository interactively in Cloud Shell before building your own.

    ```text
    Find the sample in this repository for governing MCP tools with per-tool quotas, help me
    configure it for my current Google Cloud project and Apigee dev environment, deploy and
    test it, walk me through the Apigee Debug trace for tools/list filtering, and clean up
    all created resources afterward.
    ```

## 4. Install Portable Apigee Agent Skills in Your Own Projects

To bring the same Apigee engineering and review guidance into **your own application repositories** (outside `apigee-samples`), copy or install the standalone [`apigee-agent-skills`](../samples/apigee-agent-skills.md) pack into `.agents/skills/`:

```bash
mkdir -p /path/to/your-repo/.agents/skills
cp -R apigee-agent-skills/skills/* /path/to/your-repo/.agents/skills/
```

## 5. Recommended Workflow for Custom Proxies

When building a bespoke proxy with AI assistance:

1. **Describe the capabilities you need:** State your auth model, traffic or AI controls, telemetry, and backend requirements in plain language; your assistant maps them to verified reference samples in the catalog.
2. **Apply the right reuse boundary:** Place non-bypassable organization-wide guardrails in **Shared Flows + Flow Hooks**, and proxy-specific mediation in **AFT YAML templates** (invoking Shared Flows via `FlowCallout` where needed).
3. **Validate locally before deploying:** Run `python3 tools/aft-lint/aft_lint.py --strict <proxy-dir>` (add `--skip-ex001` in repositories with custom basePath conventions).
4. **Verify live and trace:** Deploy to a development environment, run positive and negative `curl`/`jq` tests, inspect the Apigee Debug session, and clean up temporary test resources.
