<!-- cspell:ignore apihub -->
# Ecosystem & External Solutions

To keep **GoogleCloudPlatform/apigee-samples** fast, self-contained, and approachable, this repository focuses on **5-minute single-concept functional references**. Heavy multi-component infrastructure, Apigee Hybrid cluster operations, and full end-to-end solution blueprints live in dedicated companion repositories.

## Tooling Golden Path

| Layer | Endorsed Golden Path | Scoped Niche Path | Legacy / Discourage |
| :--- | :--- | :--- | :--- |
| **Landing zone & runtime infra** | Terraform (`cloud-foundation-fabric`) for GCP infra + Helm / Apigee Operator for Hybrid | `apigeecli` for ephemeral dev sandboxes | `apigeectl` (retired), ClickOps prod setup, Maven config plugin for networking |
| **API & AI proxy authoring** | AFT YAML + `gcloud apigee apis import --from-template` + `deploy` | `apigee-go-gen` for OAS-first fleets; XML + Maven strictly for JavaCallout JARs and Shared Flows | Unsupported Node.js `aft` CLI; hand-copied 15-file XML bundles |
| **Control-plane config** | `apigeecli` in CI/CD (until `gcloud apigee` adds full CRUD parity) | Terraform for slow-changing TargetServers, EnvGroups, Keystores | `apigee-config-maven-plugin` for greenfield teams |
| **API & agent catalog** | `gcloud apihub` (CI/CD) + API hub Remote MCP Server (agents/IDEs) | `apigeecli apihub` | Manual portal uploads detached from API hub |

---

## Companion Repositories & Official Docs

<div class="grid cards" markdown>

-   **Landing Zones & Networking (Terraform)**

    ---

    Production Apigee X VPC peering, Private Service Connect, Cloud Armor, External ALB, and Private CA mTLS blueprints.

    [GoogleCloudPlatform/cloud-foundation-fabric](https://github.com/GoogleCloudPlatform/cloud-foundation-fabric)

-   **End-to-End AI Gateway Reference**

    ---

    Full multi-layer AI Gateway reference covering persona-based AI Products, protocol transcoding, budgets, Model Armor, and Looker Studio telemetry.

    [ra2085/ai-gw-sample](https://github.com/ra2085/ai-gw-sample)

-   **Apigee Hybrid Cluster & Helm Ops**

    ---

    Official Apigee Hybrid installation, `overrides.yaml`, Helm diff, and cluster upgrade workflows (kept separate from proxy samples).

    [Apigee Hybrid Documentation](https://cloud.google.com/apigee/docs/hybrid/latest/what-is-hybrid)

-   **Apigee DevRel & Architecture Center**

    ---

    Multi-service end-to-end reference architectures and enterprise solution patterns across Google Cloud.

    [Apigee DevRel on GitHub](https://github.com/apigee) · [Cloud Architecture Center](https://cloud.google.com/architecture)

</div>

## CLI Tools

- [Google Cloud CLI (`gcloud apigee` and `gcloud apihub`)](https://cloud.google.com/sdk/gcloud/reference/apigee)
- [apigeecli](https://github.com/apigee/apigeecli)
- [apigee-go-gen](https://github.com/apigee/apigee-go-gen)
