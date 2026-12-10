<!-- cspell:ignore agentskills agy aftlint apihub batchCompute guardrails mcpTool PostClientFlow -->
# AI-Assisted Quickstart

Use your preferred AI coding assistant in Google Cloud Shell or your local IDE to go beyond running individual examples: combine live-verified **functional references** from this repository with the portable **Apigee Agent Skills** in [`apigee-agent-skills`](../samples/apigee-agent-skills.md) to synthesize, harden, migrate, and verify custom Apigee proxies.

## How Functional References and Skills Work Together

Rather than forcing every proxy into rigid composable templates, this repository separates two complementary building blocks:

- **Live-verified functional references ([Sample Explorer](../samples/index.md)):** Each sample isolates one Apigee capability (such as OAuth 2.0 scopes, `PromptTokenLimit`, `ParsePayload` MCP governance, or `PostClientFlow` Cloud Logging) with working AFT YAML, API Product JSON, and runnable tests.
- **Portable Apigee Agent Skills ([`apigee-agent-skills`](../samples/apigee-agent-skills.md)):** 7 `agentskills.io` skills encoding Apigee runtime security, performance, AFT YAML conventions, AI Gateway and MCP patterns, API hub workflows, and automated linting (`aft_lint.py`).

When you point a coding assistant at 2 to 3 relevant reference samples plus the skills pack, the assistant uses the samples as verified syntax baselines and applies the skills to compose a bespoke proxy tailored to your endpoints, auth model, and governance boundaries.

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
    Using oauth-client-credentials, llm-proxy-mode-and-prompt-limits, and cloud-logging as
    functional references along with the skills in apigee-agent-skills/skills/, build a new
    AFT YAML proxy for my Vertex AI chat endpoint. Require OAuth 2.0 scope "ai:chat", enforce
    a 400-token PromptTokenLimit and per-user LLMTokenQuota with OpenAI-formatted LLMResponse
    errors, invoke a shared security FlowCallout for org-wide guardrails, and log token usage
    in PostClientFlow. Validate with aft_lint.py --strict and write curl/jq tests.
    ```

=== "Gemini CLI"

    Gemini CLI (`gemini`) is pre-installed in Cloud Shell and reads `GEMINI.md` and `.agents/skills/` automatically.

    ```bash
    cd apigee-samples
    gemini
    ```

    Example prompt:

    ```text
    Use mcp-proxy-governance and apihub-mcp-and-skills-registry as baselines together with
    apigee-agent-skills/skills/apigee-ai-gateway and apigee-apihub-integration. Create an
    AFT YAML MCP proxy for my inventory MCP server with read-only vs. admin API Products,
    automatic tools/list filtering, independent per-tool quotas, and an API hub registration
    script with mcpTool schemas. Lint with aft_lint.py --strict before deploying to dev.
    ```

=== "Claude Code"

    ```bash
    cd apigee-samples
    claude
    ```

    Example prompt:

    ```text
    Read AGENTS.md and apigee-agent-skills/skills/apigee-proxy-review/SKILL.md. Audit my
    existing Apigee proxy against apigee-security-engineering and apigee-performance-engineering,
    fix any Content-Type bypasses, fault leaks, or Rhino JS anti-patterns, and verify with
    python3 tools/aft-lint/aft_lint.py --strict --include-xml.
    ```

=== "Cursor"

    Open the cloned `apigee-samples` directory in Cursor. Cursor discovers `AGENTS.md` and `.agents/rules/` automatically in chat and composer sessions.

    Reference `apigee-agent-skills/skills/` alongside 2 to 3 samples from the [Sample Explorer](../samples/index.md) when prompting Composer to scaffold or migrate a proxy.

=== "Codex"

    ```bash
    cd apigee-samples
    codex
    ```

    Codex reads `AGENTS.md` automatically. Point it at reference samples plus `apigee-agent-skills/skills/` and have it verify generated templates with `python3 tools/aft-lint/aft_lint.py --strict`.

## 3. Example Prompts by Practitioner Goal

Adapt these prompts to your own Apigee organization, backends, and security requirements:

=== "AI Gateway Synthesis"

    **Goal:** Combine OAuth scopes, prompt burst limits, per-user token budgets, Model Armor screening, and asynchronous telemetry into one bespoke proxy.

    ```text
    Use oauth-client-credentials, llm-proxy-mode-and-prompt-limits, llm-security-v2, and
    cloud-logging as functional references, following apigee-agent-skills/skills/.
    Author a single AFT YAML proxy targeting Vertex AI that:
    1. Enforces OAuth 2.0 bearer tokens with scope "llm:invoke".
    2. Screens prompts and responses with native Model Armor policies.
    3. Applies a 500-token PromptTokenLimit and per-user LLMTokenQuota keyed on x-user-id,
       returning OpenAI-compatible LLMResponse JSON on 401 and 429 faults.
    4. Logs structured latency and token counts asynchronously in PostClientFlow.
    Keep organization-wide baseline security checks in a Shared Flow via FlowCallout,
    validate with aft_lint.py --strict, and generate deploy, test, and cleanup scripts.
    ```

=== "MCP Governance & API hub"

    **Goal:** Front an internal MCP tool server with tiered access control and publish it for agent discovery.

    ```text
    Using mcp-proxy-governance and apihub-mcp-and-skills-registry as verified references
    with apigee-agent-skills/skills/, build a proxy and API hub onboarding workflow for our
    internal billing MCP server:
    1. Parse JSON-RPC 2.0 MCP tool invocations with ParsePayload.
    2. Define two API Products (analyst: read-only tools at 20 req/min; finance-admin:
       includes refund tool at 2 req/min) relying on automatic tools/list filtering.
    3. Register the server in Apigee API hub as apiStyle=mcp-api with native mcpTool
       operations and safety annotations (readOnlyHint, destructiveHint).
    Verify all proxy YAML with aft_lint.py --strict and generate end-to-end tests.
    ```

=== "Security Audit & Hardening"

    **Goal:** Review an existing proxy against Apigee runtime security and Advanced API Security baselines.

    ```text
    Follow apigee-agent-skills/skills/apigee-proxy-review and apigee-security-engineering,
    using threat-protection and advanced-api-security-actions-and-risk as references:
    1. Run aft_lint.py --strict --include-xml on ./my-proxy and perform a semantic review for
       Content-Type bypasses, JSON duplicate-key differentials, unchecked dynamic target URLs,
       and DefaultFaultRule header leaks.
    2. Patch the findings cleanly without breaking existing basePaths or contracts.
    3. Draft a Risk Assessment v2 custom profile and batchCompute verification script to score
       the hardened proxy in my dev environment.
    ```

=== "Legacy XML to AFT YAML Migration"

    **Goal:** Modernize an existing XML proxy bundle and Maven pipeline to AFT YAML and `gcloud`.

    ```text
    Use deploy-apigee-proxy-yaml and apigee-agent-skills/skills/apigee-aft-authoring as
    references to migrate ./legacy-xml-proxy to Apigee Feature Templates (template.yaml +
    features/*.yaml):
    1. Preserve the existing basePath, routes, and API Product contract.
    2. Replace Rhino JS payload extraction with AssignMessage MessageTemplate functions where
       possible, and keep any Shared Flow dependencies referenced via FlowCallout.
    3. Generate a Cloud Build pipeline using gcloud apigee apis import --from-template and
       deploy, plus curl/jq verification tests.
    4. Validate with aft_lint.py --strict.
    ```

=== "Run & Trace an Existing Sample"

    **Goal:** Try out any existing sample interactively in Cloud Shell before building your own.

    ```text
    Help me configure env.sh for mcp-proxy-governance using my current gcloud project and
    Apigee dev environment, deploy it, run the tests, walk me through the Apigee Debug
    trace for tools/list filtering, and clean up all created resources afterward.
    ```

## 4. Install Portable Apigee Agent Skills in Your Own Projects

To bring the same Apigee engineering and review guidance into **your own application repositories** (outside `apigee-samples`), copy or install the standalone [`apigee-agent-skills`](../samples/apigee-agent-skills.md) pack into `.agents/skills/`:

```bash
mkdir -p /path/to/your-repo/.agents/skills
cp -R apigee-agent-skills/skills/* /path/to/your-repo/.agents/skills/
```

## 5. Recommended Workflow for Custom Proxies

When building a bespoke proxy with AI assistance:

1. **Select 2 to 3 functional references:** Use the [Sample Explorer](../samples/index.md) or [Guides](../lenses/security.md) to identify verified baselines covering each capability you need.
2. **Apply the right reuse boundary:** Place non-bypassable organization-wide guardrails in **Shared Flows + Flow Hooks**, and proxy-specific mediation in **AFT YAML templates** (invoking Shared Flows via `FlowCallout` where needed).
3. **Validate locally before deploying:** Run `python3 tools/aft-lint/aft_lint.py --strict <proxy-dir>` (add `--skip-ex001` in repositories with custom basePath conventions).
4. **Verify live and trace:** Deploy to a development environment, run positive and negative `curl`/`jq` tests, inspect the Apigee Debug session, and clean up temporary test resources.
