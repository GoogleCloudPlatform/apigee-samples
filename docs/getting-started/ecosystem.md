<!-- cspell:ignore apihub -->
# Ecosystem & External Solutions

To keep `GoogleCloudPlatform/apigee-samples` fast, self-contained, and approachable, this repository stays focused on **5-minute single-concept functional references**. Heavy multi-component infrastructure, Apigee Hybrid cluster operations, and full end-to-end solution blueprints live in dedicated companion repositories.

## Tooling Golden Path

| Layer | Endorsed Golden Path | Scoped Niche Path | Legacy / Discourage |
| --- | --- | --- | --- |
| **Landing zone & runtime infra** | Terraform (`cloud-foundation-fabric`) for GCP infra + Helm / Apigee Operator for Hybrid | `apigeecli` for ephemeral dev sandboxes | `apigeectl` (retired), ClickOps prod setup, Maven config plugin for networking |
| **API & AI proxy authoring** | AFT YAML + `gcloud apigee apis import --from-template` + `deploy` | `apigee-go-gen` for OAS-first fleets; XML + Maven strictly for JavaCallout JARs and Shared Flows | Unsupported Node.js `aft` CLI; hand-copied 15-file XML bundles |
| **Control-plane config** | `apigeecli` in CI/CD (until `gcloud apigee` adds full CRUD parity) | Terraform for slow-changing TargetServers, EnvGroups, Keystores | `apigee-config-maven-plugin` for greenfield teams |
| **API & agent catalog** | `gcloud apihub` (CI/CD) + API hub Remote MCP Server (agents/IDEs) | `apigeecli apihub` | Manual portal uploads detached from API hub |

## Where to Find Heavy Solutions and Ops Guides

- **Apigee DevRel & Reference Architectures:** [Apigee DevRel repositories](https://github.com/apigee) and [Google Cloud Architecture Center](https://cloud.google.com/architecture) for multi-service end-to-end blueprints.
- **Landing Zones & Networking (Terraform):** [GoogleCloudPlatform/cloud-foundation-fabric](https://github.com/GoogleCloudPlatform/cloud-foundation-fabric) (Apigee X VPC peering, PSC, Cloud Armor, External ALB, and Private CA mTLS blueprints).
- **End-to-End AI Gateway Reference:** [ra2085/ai-gw-sample](https://github.com/ra2085/ai-gw-sample) (comprehensive multi-layer AI Gateway reference and docs portal pattern).
- **Apigee Hybrid Cluster & Helm Operations:** Official [Apigee Hybrid documentation](https://cloud.google.com/apigee/docs/hybrid/latest/what-is-hybrid) and external Google Cloud skills (`github.com/google/skills/tree/main/skills/cloud/`) for non-proxy cluster operations (`overrides.yaml`, `helm diff`, and upgrade workflows).
- **CLI Tools:**
  - [Google Cloud CLI (`gcloud apigee` & `gcloud apihub`)](https://cloud.google.com/sdk/gcloud/reference/apigee)
  - [apigeecli](https://github.com/apigee/apigeecli)
  - [apigee-go-gen](https://github.com/apigee/apigee-go-gen)
