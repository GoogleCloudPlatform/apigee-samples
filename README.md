<!-- cspell:ignore agy aftlint apihub guardrails llms -->
# Apigee Samples

Live-verified **5-minute functional references** for [Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/what-apigee) and [Apigee Hybrid](https://cloud.google.com/apigee/docs/hybrid/latest/what-is-hybrid), designed for both human practitioners and AI coding agents.

Each sample focuses on one clear Apigee capability with self-contained scripts (`env.sh`, `deploy-*.sh`, `test/smoke.sh`, `clean-up-*.sh`) and zero Node.js test or lint dependencies.

## Browse by Practitioner Lens

Explore the interactive filterable catalog on the **[Apigee Samples Docs Portal](https://googlecloudplatform.github.io/apigee-samples/)** or jump straight into a practitioner view:

| Practitioner Lens | Focus Areas | Guide | Agent Index |
| --- | --- | --- | --- |
| **Getting Started** | Interactive Sample Explorer, AI-Assisted Quickstart, ecosystem map | [Overview](docs/index.md) | [`docs/llms.txt`](docs/llms.txt) |
| **Security** | OAuth 2.0, JWT, external IdP, CORS, DLP, threat protection, Model Armor | [Security Lens](docs/lenses/security.md) | [`docs/llms-security.txt`](docs/llms-security.txt) |
| **Performance & AI** | LLM token quotas, semantic cache, circuit breaking, SSE, spike arrest, caching | [Performance & AI Lens](docs/lenses/performance-ai.md) | [`docs/llms-performance-ai.txt`](docs/llms-performance-ai.txt) |
| **Developer Experience** | AFT YAML + `gcloud`, CI/CD, Java/CEL callouts, Shared Flows vs. AFT | [DX Lens](docs/lenses/dev-experience.md) | [`docs/llms-dev-experience.txt`](docs/llms-dev-experience.txt) |
| **Discovery & Agentic** | API hub onboarding, developer portals, on-ramp plugins, AI agents, Skills | [Discovery Lens](docs/lenses/discovery-agentic.md) | [`docs/llms-discovery-agentic.txt`](docs/llms-discovery-agentic.txt) |
| **Operations & Analytics** | Cloud Logging, SSE logging, traffic mirroring, load balancing | [Operations Lens](docs/lenses/operations-analytics.md) | [`docs/llms-operations-analytics.txt`](docs/llms-operations-analytics.txt) |

## Quickstart

### Prerequisites

1. A Google Cloud project with [Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro) (or [Apigee Hybrid](https://cloud.google.com/apigee/docs/hybrid/latest/what-is-hybrid)) and [external routing](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) configured.
2. `gcloud`, `curl`, and `jq` on your `$PATH` (pre-installed in Cloud Shell).

### Run any sample in 3 commands

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/spike-arrest
# Edit env.sh with your PROJECT, APIGEE_ENV, and APIGEE_HOST
source ./env.sh && ./deploy-spike-arrest.sh
```

Every modern sample runs its own zero-dependency `./test/smoke.sh` suite and prints clickable Cloud Console links for Apigee Debug and Develop. Clean up when finished with `./clean-up-*.sh`.

### AI-Assisted Quickstart (Cloud Shell or Local IDE)

Open the repo in Cloud Shell and use **Antigravity CLI (`agy`)**, **Gemini CLI (`gemini`)**, Claude Code, Cursor, or Codex with the built-in [AI-Assisted Quickstart](docs/getting-started/ai-quickstart.md):

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://shell.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_open_in_editor=README.md&cloudshell_print=.agents/cloudshell-quickstart.txt)

## For AI Coding Agents

- **Discovery indexes:** Read [`docs/llms.txt`](docs/llms.txt) (or [`docs/llms-full.txt`](docs/llms-full.txt)) to find verified active functional references (deprecated v1 samples are excluded from default recommendations).
- **Zero-Node static linter:** Validate Apigee Feature Templates (`template.yaml` + `features/*.yaml`) and XML bundles locally with `python3 tools/aft-lint/aft_lint.py --strict <sample-dir>`.
- **Maintainer rules:** Contributors and agents modifying this repository must follow [AGENTS.md](AGENTS.md) and `.agents/rules/`.

## Scope and External Solutions

`apigee-samples` focuses on lightweight 5-minute proxy and API functional references. Heavy multi-component solutions (Apigee Hybrid cluster/Helm operations, multi-VPC Terraform landing zones, and full end-to-end AI gateway topologies) live in external repositories linked from the [Ecosystem & External Solutions](docs/getting-started/ecosystem.md) guide.

## Resources

- [Apigee Documentation](https://cloud.google.com/apigee/docs)
- [Apigee Accelerator Video Playlist](https://goo.gle/ApigeeAcceleratorSeries)
- [Google Cloud Community - Apigee Forum](https://www.googlecloudcommunity.com/gc/Apigee/bd-p/cloud-apigee)
- [Contributing Guidelines](./CONTRIBUTING.md)

## License

All solutions within this repository are provided under the [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0) license. See [LICENSE.txt](./LICENSE.txt) for details.

## Not Google Product Clause

This is not an officially supported Google product, nor is it part of an official Google product.
