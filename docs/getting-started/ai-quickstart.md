<!-- cspell:ignore agy aftlint apihub guardrails -->
# AI-Assisted Quickstart

Use your preferred AI coding assistant in Google Cloud Shell or your local IDE to deploy samples, inspect Apigee Debug traces, customize policies, or build new proxies grounded in verified patterns from this repository.

## 1. Open in Cloud Shell

Launch Google Cloud Shell with the repository pre-cloned and ready for interactive exploration:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://shell.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_open_in_editor=README.md&cloudshell_print=.agents/cloudshell-quickstart.txt)

## 2. Start Your Coding Assistant

The repository includes `AGENTS.md`, `GEMINI.md`, and `.agents/` workflows so supported assistants automatically understand how samples are structured, linted, and deployed.

=== "Antigravity CLI (Pre-installed in Cloud Shell)"

    Antigravity CLI (`agy`) is pre-installed in Google Cloud Shell.

    ```bash
    cd apigee-samples
    agy
    ```

    Example prompt:

    ```text
    Help me configure env.sh, deploy oauth-client-credentials to my Apigee dev environment,
    run the smoke tests, inspect the Apigee Debug session, and clean up afterward.
    ```

=== "Gemini CLI"

    Gemini CLI (`gemini`) is also pre-installed in Cloud Shell and reads `GEMINI.md` and `.agents/skills/` automatically.

    ```bash
    cd apigee-samples
    gemini
    ```

    Example prompt:

    ```text
    Deploy and test spike-arrest in my current GCP project, then clean up the deployed resources.
    ```

=== "Claude Code"

    ```bash
    cd apigee-samples
    claude
    ```

    Ask Claude Code to read `AGENTS.md` and inspect relevant samples before creating or modifying an Apigee proxy.

=== "Cursor"

    Open the cloned `apigee-samples` directory in Cursor. Cursor discovers `AGENTS.md` and `.agents/rules/` automatically in chat and composer sessions.

=== "Codex"

    ```bash
    cd apigee-samples
    codex
    ```

    Codex reads `AGENTS.md` automatically and can run `python3 tools/aft-lint/aft_lint.py --strict` to check generated AFT YAML proxies before deployment.

## 3. Install Portable Apigee Agent Skills in Your Own Projects

If you want your coding assistant to apply Apigee best practices inside **your own application repositories** (outside `apigee-samples`), install the standalone [`apigee-agent-skills`](../samples/apigee-agent-skills.md) pack. It bundles 7 portable `agentskills.io` skills covering AFT YAML authoring, deployment, security hardening, performance tuning, AI Gateway and MCP policies, API hub integration, and automated proxy review.

## 4. Recommended Workflow for Custom Proxies

When using an AI assistant to build a bespoke proxy from samples in this repository:

1. **Pick reference samples:** Use the [Sample Explorer](../samples/index.md) to identify 2 to 3 samples matching the capabilities you need (for example, [`oauth-client-credentials`](../samples/oauth-client-credentials.md), [`llm-proxy-mode-and-prompt-limits`](../samples/llm-proxy-mode-and-prompt-limits.md), and [`cloud-logging`](../samples/cloud-logging.md)).
2. **Place policies at the right boundary:** Put organization-wide guardrails in **Shared Flows + Flow Hooks**, and proxy-specific flows in **AFT YAML templates** (invoking Shared Flows via `FlowCallout` where needed).
3. **Validate locally before deploying:** Run `python3 tools/aft-lint/aft_lint.py --strict <proxy-dir>` (add `--skip-ex001` in repositories with custom basePath conventions).
4. **Verify live and trace:** Deploy to a development environment, test both positive and negative paths with `curl` and `jq`, inspect the Apigee Debug session, and clean up temporary test resources.
