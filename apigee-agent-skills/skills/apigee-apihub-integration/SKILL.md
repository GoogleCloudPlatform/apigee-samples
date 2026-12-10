---
name: apigee-apihub-integration
description: Onboards APIs, OpenAPI specs, MCP servers, and agent skills into Apigee API hub using gcloud apihub, API hub Remote MCP Server, Spectral linting, and developer portal publishing.
---

<!-- cspell:ignore apihub -->

# Apigee API hub Integration and Governance

Use this skill when registering APIs, OpenAPI specifications, MCP servers, or agentic skills in Apigee API hub, enforcing OpenAPI linting, or publishing managed APIs to an Apigee Integrated Developer Portal.

## 1. Golden Path Tooling

- **CI/CD & automation:** Prefer `gcloud apihub` for registering APIs, versions, specs, deployments, and attributes (or `apigeecli apihub` where specific portal or plugin subcommands are needed).
- **AI agents & IDEs:** Connect to the **API hub Remote MCP Server** (`https://apihub.googleapis.com/mcp`) for semantic API discovery, operation lookup, dependency inspection, and `ConfigureAndDeployServer` workflows.
- **Multi-gateway ingestion:** Use built-in API hub on-ramp plugins (AWS API Gateway, Azure APIM via Event Grid + Workload Identity Federation, Kong, Apigee X/Hybrid) instead of ad-hoc portal uploads detached from API hub.

## 2. Core Lifecycle Pattern (Unmanaged -> Managed -> Portal)

1. **Discover and register unmanaged APIs:** Create the API resource, version, OpenAPI spec (`oas.yaml`), and `Unmanaged` deployment in API hub so shadow or external APIs gain visibility immediately.
2. **Apply OpenAPI governance:** Use API hub Spectral linting rulesets (for OpenAPI 3.0 and 3.1 specs) to enforce naming, auth schemes, error schemas, and versioning standards before deployment.
3. **Promote to managed Apigee proxy:** Deploy an Apigee proxy + API Product (`--envs "$APIGEE_ENV"`, never hardcoding `"dev"`), add the managed `Apigee` deployment to the API hub version, and update the spec server URL to the managed Apigee hostname.
4. **Publish to Integrated Developer Portal:** Create or update the portal catalog entry (`apigeecli apidocs create` / `documentation update`) linked to the managed API Product and spec, and link the live portal documentation URL back onto the API hub deployment.
5. **Govern agentic tools & MCP servers:** Register MCP servers and agentic skills in API hub alongside REST APIs so AI agents discover approved, governed endpoints through one central registry.

## 3. Operational Hygiene Checklist

- Always derive `APIGEE_PORTAL_ID` cleanly from `APIGEE_PORTAL_URL` (`${APIGEE_PORTAL_URL/.apigee.io/}`) in both deploy and cleanup scripts.
- Ensure cleanup scripts remove API hub specs/versions/deployments (`--force` on API delete where supported), portal catalog docs, API Products, and proxies idempotently.
- Never embed static API keys or service account JSON secrets in OpenAPI specs or API hub deployment metadata.

## 4. MCP Registry and Managed Deployment Reference

Read [references/mcp-registry-and-deployments.md](references/mcp-registry-and-deployments.md) for verified API hub REST payloads (`apiStyle: mcp-api`, native `mcpTool` operations with safety annotations, `STRICT` base64 OpenAPI upload, and managed Apigee `Deployment` creation and version linkage).
