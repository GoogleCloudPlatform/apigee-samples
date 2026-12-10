<!-- cspell:ignore agy aftlint apihub guardrails llms -->
# Apigee Samples

Welcome to the modernized documentation portal for **GoogleCloudPlatform/apigee-samples**.

This repository focuses on **5-minute functional references**: small, self-contained, live-verified Apigee X and Apigee Hybrid samples that demonstrate one capability idiomatically. Human practitioners can deploy, trace, and understand a pattern in minutes, while AI coding agents can read 2 to 3 verified functional references alongside Apigee Skills to synthesize clean, bespoke proxies without fighting brittle multi-feature template merges.

## Choose Your Practitioner Lens

| Lens | What you will find | Start here |
| --- | --- | --- |
| **Security** | OAuth 2.0 client credentials and scopes, external IdP JWTs, CORS, DLP, threat protection, Model Armor, and mTLS | [Security Lens](lenses/security.md) |
| **Performance & AI** | LLM token quotas, semantic caching, multi-provider routing, circuit breaking, SSE streaming, spike arrest, and caching | [Performance & AI Lens](lenses/performance-ai.md) |
| **Developer Experience** | AFT YAML + `gcloud` authoring, Cloud Build CI/CD, Java and CEL callouts, Shared Flows vs. AFT boundary, and zero-Node linting | [Developer Experience Lens](lenses/dev-experience.md) |
| **Discovery & Agentic** | API hub onboarding, developer portals, AWS/Azure on-ramp plugins, Vertex AI agents, and customer Apigee Skills | [Discovery & Agentic Lens](lenses/discovery-agentic.md) |
| **Operations & Analytics** | PostClientFlow Cloud Logging, SSE logging, traffic mirroring Shared Flows, and load balancer exposure | [Operations & Analytics Lens](lenses/operations-analytics.md) |

## Quick Entry Points

- **[Interactive Sample Explorer](getting-started/catalog.md):** Search and filter all samples by Practitioner Lens, Apigee X vs. Hybrid compatibility, format (`aft-yaml`, `xml-proxy`, `java-callout`), and policy.
- **[AI-Assisted Quickstart](getting-started/ai-quickstart.md):** Use Antigravity CLI (`agy`), Gemini CLI (`gemini`), Claude Code, Cursor, or Codex in Cloud Shell or your local IDE.
- **[Ecosystem & External Solutions](getting-started/ecosystem.md):** Where to go for Apigee Hybrid cluster/Helm operations, multi-VPC Terraform landing zones, and full end-to-end reference architectures.

## Machine-Readable Indexes for AI Agents

Every active sample is indexed from its verified `metadata.yaml` (deprecated v1 samples are excluded from default recommendations):

- [`llms.txt`](llms.txt): Concise index of all active samples and per-lens feeds
- [`llms-full.txt`](llms-full.txt): Complete active reference catalog including policies, compatibility notes, and scripts
- [`assets/catalog.json`](assets/catalog.json): Structured JSON backing the interactive Sample Explorer

## Platform Portability Policy

Proxy samples in `apigee-samples` stay lightweight, single-concept, and free of Apigee Hybrid cluster or Helm configuration. Every sample carries a 1-line compatibility disclaimer in its `README.md` and `metadata.yaml` stating whether it runs on both Apigee X and Apigee Hybrid or relies on an Apigee X only feature or minimum Hybrid runtime version.
