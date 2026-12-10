<!-- cspell:ignore agentskills agy aftlint apihub guardrails opentelemetry PostClientFlow -->
# <img src="docs/img/Apigee-512-color.png" alt="Apigee Logo" width="40" style="vertical-align: middle; margin-right: 8px;" /> Apigee Samples

[![Documentation](https://img.shields.io/badge/docs-GitHub_Pages-blue.svg)](https://googlecloudplatform.github.io/apigee-samples/)
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE.txt)

Ready-to-run configuration examples for **[Apigee](https://cloud.google.com/apigee/docs/api-platform/get-started/what-apigee)** covering API security, AI Gateway and LLM governance, Model Context Protocol (MCP) tool controls, API hub discovery, observability, and CI/CD automation. Every sample is self-contained so you can deploy, trace, test, and tear down individual capabilities in minutes, or pair them with portable **Apigee Agent Skills** so your AI coding assistant builds custom proxies with you.

Full documentation and the interactive Sample Explorer are available at **[https://googlecloudplatform.github.io/apigee-samples/](https://googlecloudplatform.github.io/apigee-samples/)**.

---

## Core Concept: Working Samples + Agent Skills

Rather than bundling everything into a monolithic template, each directory isolates one Apigee capability using declarative **Apigee Feature Templates (YAML)** and `gcloud` (with standard XML bundles preserved where required, such as Shared Flows and Java callouts):

| Focus Area | Capabilities Covered | Representative Samples | Guide |
| :--- | :--- | :--- | :--- |
| **Security** | OAuth 2.0 scopes, external IdP JWTs, CORS, Cloud DLP redaction, threat protection, Model Armor, mTLS, Advanced API Security | [`oauth-client-credentials`](oauth-client-credentials/), [`llm-security-v2`](llm-security-v2/), [`advanced-api-security-actions-and-risk`](advanced-api-security-actions-and-risk/) | [Security Guide](https://googlecloudplatform.github.io/apigee-samples/lenses/security/) |
| **AI Gateway & Agents** | Native LLM proxy mode, prompt burst limits, per-user token quotas, semantic caching, multi-provider routing, SSE guardrails, MCP tool governance | [`llm-proxy-mode-and-prompt-limits`](llm-proxy-mode-and-prompt-limits/), [`llm-sse-security`](llm-sse-security/), [`mcp-proxy-governance`](mcp-proxy-governance/) | [AI Gateway & Agents Guide](https://googlecloudplatform.github.io/apigee-samples/lenses/ai-gateway/) |
| **API Hub & Discovery** | API hub cataloging, MCP and skills registry, integrated developer portals, AWS/Azure multi-gateway plugins | [`apihub-mcp-and-skills-registry`](apihub-mcp-and-skills-registry/), [`apihub-portal-publish`](apihub-portal-publish/), [`apihub-plugins`](apihub-plugins/README.md) | [API Hub & Discovery Guide](https://googlecloudplatform.github.io/apigee-samples/lenses/api-hub-discovery/) |
| **Developer Experience** | AFT YAML + `gcloud`, Cloud Build CI/CD, Java/CEL callouts, Shared Flows vs. AFT boundaries, offline linting, portable Agent Skills | [`deploy-apigee-proxy-yaml`](deploy-apigee-proxy-yaml/), [`apigee-agent-skills`](apigee-agent-skills/README.md), [`java-callout`](java-callout/) | [Developer Experience Guide](https://googlecloudplatform.github.io/apigee-samples/lenses/dev-experience/) |
| **Performance & Operations** | Caching, spike arrest, gRPC, WebSockets, OpenTelemetry Cloud Trace, async `PostClientFlow` logging, SSE telemetry, shadow mirroring | [`distributed-tracing-opentelemetry`](distributed-tracing-opentelemetry/), [`cloud-logging`](cloud-logging/), [`traffic-mirroring-sharedflow`](traffic-mirroring-sharedflow/) | [Performance & Operations Guide](https://googlecloudplatform.github.io/apigee-samples/lenses/performance-operations/) |

---

## Quickstart (5 Minutes)

> **Prerequisites:** A Google Cloud project with [Apigee](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) and [external routing](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) configured, plus `gcloud`, `curl`, and `jq` (all pre-installed in Google Cloud Shell).

### 1. Launch in Cloud Shell (Zero Local Setup)

Open the repository directly in Cloud Shell or browse individual walkthroughs in the [Sample Explorer](https://googlecloudplatform.github.io/apigee-samples/samples/):

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://shell.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_open_in_editor=README.md&cloudshell_print=.agents/cloudshell-quickstart.txt)

### 2. Author Declaratively and Deploy with `gcloud`

Modern samples define proxies as concise AFT YAML templates and deploy directly with the `gcloud` CLI:

```yaml
# template.yaml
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

```bash
# 1. Run any sample end to end (configure env.sh, deploy, test, and clean up)
cd spike-arrest
source ./env.sh
./deploy-spike-arrest.sh
./clean-up-spike-arrest.sh

# 2. Or import and deploy your own AFT YAML proxy directly with gcloud
gcloud apigee apis import my-api-proxy \
  --from-template=template.yaml \
  --organization="$PROJECT"

gcloud apigee apis deploy 1 \
  --api=my-api-proxy \
  --environment="$APIGEE_ENV" \
  --organization="$PROJECT" \
  --override
```

### 3. Build Custom Proxies with Your AI Coding Assistant

This repository includes `AGENTS.md`, `GEMINI.md`, and 7 portable `agentskills.io` skills under [`apigee-agent-skills/`](apigee-agent-skills/README.md). Launch your assistant from the repo root (Antigravity CLI `agy` and Gemini CLI `gemini` are pre-installed in Cloud Shell, alongside Claude Code, Cursor, and Codex):

```bash
cd apigee-samples
agy      # or: gemini / claude / codex
```

Describe the API, LLM, or MCP controls you need in plain language (see example prompts in the [AI-Assisted Quickstart](https://googlecloudplatform.github.io/apigee-samples/getting-started/ai-quickstart/)), or copy `apigee-agent-skills/skills/` into your own application repositories.

---

## Documentation Navigation

The documentation portal is organized into four task-oriented sections:

| Section | Pages & Guides | What You Will Find |
| :--- | :--- | :--- |
| **1. Getting Started** | - [Portal Overview](https://googlecloudplatform.github.io/apigee-samples/)<br>- [Interactive Sample Explorer](https://googlecloudplatform.github.io/apigee-samples/samples/)<br>- [Ecosystem & Tooling](https://googlecloudplatform.github.io/apigee-samples/getting-started/ecosystem/) | Filterable catalog by policy, format, and Apigee X / Hybrid support, plus tool selection across `gcloud`, `apigeecli`, `apigee-go-gen`, and Terraform. |
| **2. Practitioner Guides** | - [Security](https://googlecloudplatform.github.io/apigee-samples/lenses/security/)<br>- [AI Gateway & Agents](https://googlecloudplatform.github.io/apigee-samples/lenses/ai-gateway/)<br>- [API Hub & Discovery](https://googlecloudplatform.github.io/apigee-samples/lenses/api-hub-discovery/)<br>- [Developer Experience](https://googlecloudplatform.github.io/apigee-samples/lenses/dev-experience/)<br>- [Performance & Operations](https://googlecloudplatform.github.io/apigee-samples/lenses/performance-operations/) | Decision matrices, runtime trade-offs, Shared Flows vs. AFT boundaries, and direct links to working samples. |
| **3. AI-Assisted Workflows** | - [AI-Assisted Quickstart](https://googlecloudplatform.github.io/apigee-samples/getting-started/ai-quickstart/)<br>- [Portable Apigee Agent Skills](apigee-agent-skills/README.md)<br>- [Repository Agent Guide (`AGENTS.md`)](AGENTS.md) | Practitioner prompts for proxy synthesis, MCP governance, security hardening, and XML-to-AFT migration, plus installable skills for external repos. |
| **4. Tooling & Community** | - [AFT YAML Linter (`tools/aft-lint`)](tools/aft-lint/aft_lint.py)<br>- [Contributing Guidelines](CONTRIBUTING.md)<br>- [Apigee Documentation](https://cloud.google.com/apigee/docs)<br>- [Apigee Accelerator Video Playlist](https://goo.gle/ApigeeAcceleratorSeries)<br>- [Apigee Community Forum](https://www.googlecloudcommunity.com/gc/Apigee/bd-p/cloud-apigee) | Offline static validation (`python3 tools/aft-lint/aft_lint.py --strict .`), PR guidelines, official docs, video walkthroughs, and community forum. |

---

## License

All solutions within this repository are provided under the **Apache License, Version 2.0**. See [LICENSE.txt](LICENSE.txt) or [https://www.apache.org/licenses/LICENSE-2.0](https://www.apache.org/licenses/LICENSE-2.0) for details.

> **Disclaimer:** This is not an officially supported Google product, nor is it part of an official Google product.
