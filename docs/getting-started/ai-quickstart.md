<!-- cspell:ignore agy aftlint apihub guardrails llms -->
# AI-Assisted Quickstart

Individual sample READMEs stay AI-CLI agnostic (plain 1-command deploy, smoke test, and cleanup) so they remain clean regardless of which coding assistant you use. This central guide covers running and extending `apigee-samples` with AI coding agents in Cloud Shell or locally.

## 1. Open in Cloud Shell

Click the button below to clone the repository in Cloud Shell with GA parameters (`cloudshell_open_in_editor` and `cloudshell_print`):

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://shell.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_open_in_editor=README.md&cloudshell_print=.agents/cloudshell-quickstart.txt)

## 2. Launch Your AI CLI

All supported agents read the shared root `AGENTS.md`, `.agents/rules/`, and `.agents/skills/` conventions automatically.

=== "Antigravity CLI (Recommended in Cloud Shell)"

    Antigravity CLI (`agy`) is pre-installed in Google Cloud Shell (`/usr/bin/agy`).

    ```bash
    cd apigee-samples
    agy
    ```

    Example prompt:

    ```text
    Using .agents/skills/apigee-sample-runner/SKILL.md, help me configure env.sh,
    deploy oauth-client-credentials, open the Apigee Debug link, run test/smoke.sh,
    and clean up afterward.
    ```

=== "Gemini CLI"

    Gemini CLI (`gemini`) is also pre-installed in Cloud Shell and automatically loads `GEMINI.md` and `.agents/skills/`.

    ```bash
    cd apigee-samples
    gemini
    ```

    Example prompt:

    ```text
    Help me deploy and verify spike-arrest in my current GCP project, then clean up.
    ```

=== "Claude Code"

    ```bash
    cd apigee-samples
    claude
    ```

    Point Claude Code to `AGENTS.md` and `docs/llms.txt` to inspect active functional references before generating or modifying a proxy.

=== "Cursor"

    Open the cloned `apigee-samples` folder in Cursor. Cursor discovers `AGENTS.md` and `.agents/rules/` automatically when you open a chat or composer session.

=== "Codex"

    ```bash
    cd apigee-samples
    codex
    ```

    Codex loads root `AGENTS.md` automatically and can invoke `python3 tools/aft-lint/aft_lint.py --strict` to verify generated AFT YAML proxies before deployment.

## 3. How Agents Synthesize Bespoke Proxies Safely

Rather than forcing brittle multi-feature AFT merges across opaque modules, guide your agent through this four-step loop:

1. **Discover:** Read [`llms.txt`](../llms.txt) or a per-lens index (for example, [`llms-security.txt`](../llms-security.txt)) to select 2 to 3 live-verified functional references matching your requirements.
2. **Apply engineering guardrails:** Follow the Apigee Skills boundary separating guaranteed org/env enforcement (Shared Flows + Flow Hooks) from proxy-local modularization (AFT templates via `FlowCallout`), plus security and performance baselines.
3. **Pre-flight lint offline:** Run `python3 tools/aft-lint/aft_lint.py --strict <proxy-dir>` (use `--skip-ex001` in your own non-samples repository) before calling `gcloud apigee apis import`.
4. **Verify live:** Deploy, run a zero-dependency `curl` + `jq` smoke test covering both happy paths and negative security probes, inspect the printed Apigee Debug deep link, and clean up.
