<!-- cspell:ignore agy aftlint apihub guardrails -->
# Apigee Samples

Ready-to-run configuration examples for [Google Cloud Apigee](https://cloud.google.com/apigee/docs/api-platform/get-started/what-apigee) covering API security, AI Gateway and LLM governance, MCP tool controls, API hub discovery, and CI/CD automation.

Each sample isolates a focused capability with self-contained deployment, test, and cleanup scripts so you can deploy and explore patterns in minutes.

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

Choose how you want to start:

1. **Try in Cloud Shell (zero local setup):** Open any sample on the [Docs Portal](https://googlecloudplatform.github.io/apigee-samples/samples/) and click **Open in Cloud Shell**, or launch the full repo directly:

   [![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://shell.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_open_in_editor=README.md&cloudshell_print=.agents/cloudshell-quickstart.txt)

2. **Build custom proxies with an AI coding assistant:** Follow the [AI-Assisted Quickstart](docs/getting-started/ai-quickstart.md) to describe the Apigee capabilities you need in plain language using Antigravity CLI (`agy`), Gemini CLI (`gemini`), Claude Code, Cursor, or Codex.

3. **Clone and run locally:** Every sample directory is self-contained (declarative config, `env.sh`, deploy, test, and cleanup scripts) and runs with `gcloud`, `curl`, and `jq` against a Google Cloud project with [Apigee](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) and [external routing](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) configured.

## Portable Skills & Contributing

- **Install Apigee Agent Skills in your own repos:** Copy the 7 standalone skills from [`apigee-agent-skills/`](apigee-agent-skills/README.md) into any workspace.
- **Contribute or validate samples:** See [CONTRIBUTING.md](./CONTRIBUTING.md), [AGENTS.md](AGENTS.md), `python3 tools/aft-lint/aft_lint.py --strict .`, and `python3 tools/catalog/check_docs_quality.py`.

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
