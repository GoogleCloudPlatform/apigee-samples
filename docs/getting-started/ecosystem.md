<!-- cspell:ignore apihub -->
# Ecosystem & Companion Repositories

**GoogleCloudPlatform/apigee-samples** focuses on self-contained, runnable examples you can deploy and verify in minutes. For full infrastructure landing zones, Apigee Hybrid cluster operations, and multi-service enterprise architectures, use the official tooling and companion repositories below.

## Choosing the Right Tool for Each Layer

| Layer | Recommended Default | Alternatives & Specialized Tooling |
| :--- | :--- | :--- |
| **Landing zone & runtime infra** | Terraform (`cloud-foundation-fabric`) for GCP networking and Apigee X; Helm and the Apigee Operator for Apigee Hybrid clusters | `apigeecli` for quick sandbox and developer environments |
| **API & AI proxy authoring** | Apigee Feature Templates (AFT YAML) with `gcloud apigee apis import --from-template` and `deploy` | `apigee-go-gen` for OpenAPI-driven proxy generation; XML bundles with Maven for Java callouts and Shared Flows |
| **Control-plane configuration** | `apigeecli` for automated CI/CD of API Products, Developers, Apps, KVMs, TargetServers, and Shared Flows | Terraform for long-lived infrastructure resources (TargetServers, EnvGroups, Keystores) |
| **API & agent catalog** | `gcloud apihub` in CI/CD pipelines and the API hub Remote MCP Server for AI clients and IDEs | `apigeecli apihub` and built-in AWS/Azure on-ramp plugins for multi-gateway discovery |

---

## Companion Repositories & Official Docs

<div class="grid cards" markdown>

-   **Landing Zones & Networking (Terraform)**

    ---

    Production Apigee X VPC peering, Private Service Connect, Cloud Armor, External Application Load Balancers, and Private CA mTLS modules.

    [GoogleCloudPlatform/cloud-foundation-fabric](https://github.com/GoogleCloudPlatform/cloud-foundation-fabric)

-   **AI Gateway Docs & Feature Templates**

    ---

    Official Apigee AI Gateway documentation for LLM and MCP policies, plus the official Apigee Feature Templates starter repository.

    [Apigee AI Capabilities Docs](https://cloud.google.com/apigee/docs/api-platform/get-started/ai-capabilities) · [gcp-samples/apigee-template-repository](https://github.com/gcp-samples/apigee-template-repository)

-   **Apigee Hybrid Cluster & Helm Operations**

    ---

    Official guides for Apigee Hybrid installation, `overrides.yaml` configuration, Helm upgrades, and Kubernetes runtime management.

    [Apigee Hybrid Documentation](https://cloud.google.com/apigee/docs/hybrid/latest/what-is-hybrid)

-   **Apigee DevRel & Architecture Center**

    ---

    Multi-service reference architectures, developer tutorials, and enterprise integration patterns across Google Cloud.

    [Apigee DevRel on GitHub](https://github.com/apigee) · [Cloud Architecture Center](https://cloud.google.com/architecture)

</div>

## CLI Tools

- [Google Cloud CLI (`gcloud apigee` and `gcloud apihub`)](https://cloud.google.com/sdk/gcloud/reference/apigee)
- [apigeecli](https://github.com/apigee/apigeecli)
- [apigee-go-gen](https://github.com/apigee/apigee-go-gen)
