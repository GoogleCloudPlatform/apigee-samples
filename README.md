<!-- cspell:ignore agy aftlint apihub guardrails -->
# Apigee Samples

Self-contained, runnable configuration samples for [Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/what-apigee) and [Apigee Hybrid](https://cloud.google.com/apigee/docs/hybrid/latest/what-is-hybrid).

Each sample isolates a focused API management or AI Gateway capability with automated deployment (`deploy-*.sh`), verification (`test/smoke.sh`), and cleanup (`clean-up-*.sh`) scripts so you can test and trace patterns in minutes.

## Documentation Portal & Sample Explorer

Browse the filterable catalog, quickstarts, and practitioner guides on the **[Apigee Samples Docs Portal](https://googlecloudplatform.github.io/apigee-samples/)**, or jump directly into a track:

| Practitioner Track | Focus Areas | Guide |
| :--- | :--- | :--- |
| **Getting Started** | Interactive Sample Explorer, AI-Assisted Quickstart, companion repos | [Overview](docs/index.md) · [Sample Explorer](docs/samples/index.md) |
| **Security** | OAuth 2.0, JWT, external IdP, CORS, DLP, threat protection, Model Armor, mTLS, Advanced API Security | [Security](docs/lenses/security.md) |
| **Performance & AI** | LLM proxy mode, prompt token limits, token quotas, semantic cache, routing, circuit breaking, SSE, caching | [Performance & AI](docs/lenses/performance-ai.md) |
| **Developer Experience** | AFT YAML + `gcloud`, Cloud Build CI/CD, Java/CEL callouts, Shared Flows vs. AFT, offline linting | [Developer Experience](docs/lenses/dev-experience.md) |
| **Discovery & Agentic** | MCP governance, API hub registry, developer portals, AWS/Azure plugins, Apigee Agent Skills | [Discovery & Agentic](docs/lenses/discovery-agentic.md) |
| **Operations & Analytics** | Cloud Logging, SSE logging, traffic mirroring, monitoring conditions, load balancing | [Operations & Analytics](docs/lenses/operations-analytics.md) |

## Quickstart

### Prerequisites

1. A Google Cloud project with [Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) or [Apigee Hybrid](https://cloud.google.com/apigee/docs/hybrid/latest/what-is-hybrid) and [external routing](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) configured.
2. `gcloud`, `curl`, and `jq` installed (all pre-installed in Google Cloud Shell).

### Run any sample in 3 commands

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/spike-arrest
# Edit env.sh with your PROJECT, APIGEE_ENV, and APIGEE_HOST
source ./env.sh && ./deploy-spike-arrest.sh
```

Each deployment script runs automated smoke tests and prints direct Google Cloud Console links to the Apigee Debug and Develop pages. Clean up when finished with `./clean-up-*.sh`.

### Open in Cloud Shell

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://shell.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_open_in_editor=README.md&cloudshell_print=.agents/cloudshell-quickstart.txt)

## Using with AI Coding Assistants

- **Interactive quickstart:** Follow the [AI-Assisted Quickstart](docs/getting-started/ai-quickstart.md) to run or customize samples with Antigravity CLI (`agy`), Gemini CLI (`gemini`), Claude Code, Cursor, or Codex.
- **Portable Apigee Skills:** Install [`apigee-agent-skills/`](apigee-agent-skills/README.md) to bring 7 Apigee proxy engineering and review skills into your own repositories.
- **Contributors:** See [CONTRIBUTING.md](./CONTRIBUTING.md), [AGENTS.md](AGENTS.md), and `python3 tools/aft-lint/aft_lint.py --strict .` for repository validation workflows.

## Companion Repositories

For Terraform landing zones, Apigee Hybrid cluster/Helm operations, and full multi-service architectures, see the [Ecosystem & Companion Repositories](docs/getting-started/ecosystem.md) guide.

## Resources

- [Apigee Documentation](https://cloud.google.com/apigee/docs)
- [Apigee Accelerator Video Playlist](https://goo.gle/ApigeeAcceleratorSeries)
- [Google Cloud Community - Apigee Forum](https://www.googlecloudcommunity.com/gc/Apigee/bd-p/cloud-apigee)
- [Contributing Guidelines](./CONTRIBUTING.md)

## License

All solutions within this repository are provided under the [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0) license. See [LICENSE.txt](./LICENSE.txt) for details.

## Not Google Product Clause

This is not an officially supported Google product, nor is it part of an official Google product.
