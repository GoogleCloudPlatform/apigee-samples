<!-- cspell:ignore apihub apiproxy agentskills -->
# API hub MCP and Agentic Skills Registry

This sample demonstrates how to use Apigee API hub as a centralized discovery and governance registry for Model Context Protocol (MCP) servers and `agentskills.io` agentic skill manifests using `gcloud apihub` and the API hub REST API.

**Compatibility:** Works with Apigee API hub (Google Cloud managed service) alongside Apigee X, Apigee Hybrid, or third-party gateways. Composing MCP discovery proxies via `gcloud apihub locations configure-and-deploy-server` currently targets Apigee X runtimes attached to API hub.

## What this sample demonstrates

- **Agentic taxonomy (`sample-agent-capability-type`):** Creates a user-defined API hub enum attribute classifying catalog entries as `mcp-tool-server`, `agent-skill`, or `a2a-agent`.
- **First-class MCP API and native `mcpTool` registration (`apiStyle: mcp-api`):** Registers `sample-weather-mcp-server` with API hub's native `mcp-api` style, creates version `v1-0-0`, uploads `specs/weather-tools-openapi.yaml`, and registers two native `mcpTool` operations (`get_current_weather`, `get_weather_forecast`) with MCP safety annotations (`readOnlyHint`, `destructiveHint`, `idempotentHint`) and JSON input/output schemas.
- **Agentic skill catalog entry:** Registers `sample-apigee-review-skill` tagged as `agent-skill` with version `v1-0-0` and a documentation link to the skill package, providing centralized IAM governance and Cloud Audit Logs across agent runtimes.
- **Discovery verification:** Queries API hub's `:searchResources` endpoint and `gcloud apihub` CLI to verify that both humans and AI agents can discover registered tools and skills.

## Prerequisites

1. A Google Cloud project with an active **Apigee API hub** instance provisioned.
2. `gcloud` CLI (with `gcloud apihub` commands), `curl`, and `jq`.
3. IAM role **API Hub Admin** (`roles/apihub.admin`) or equivalent permissions to create attributes, APIs, versions, and specs.

## Quickstart with Cloud Shell

Launch the interactive Cloud Shell tutorial to walk through this sample step by step:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=apihub-mcp-and-skills-registry/docs/cloudshell-tutorial.md)

## Quickstart

1. Edit `env.sh` with your Google Cloud project ID and API hub region (for example, `us-central1`), then load it:

   ```bash
   source ./env.sh
   ```

2. Register the custom attribute, MCP server API, OpenAPI spec, and agent skill entry, then run the smoke tests:

   ```bash
   ./deploy-apihub-mcp-and-skills-registry.sh
   ```

## Composing an Apigee X MCP Discovery Proxy from API hub

When your Apigee X runtime project is attached to API hub and your deployed Apigee proxy includes an OpenAPI specification, you can compose selected operations into an Apigee X MCP Discovery Proxy directly from the CLI using the schema in `specs/mcp-tools-compose-example.yaml`:

```bash
gcloud apihub locations configure-and-deploy-server "$APIHUB_REGION" \
  --project="$PROJECT" \
  --mcp-tools-from-file=specs/mcp-tools-compose-example.yaml \
  --apigee-x-environment="<APIGEE_ENV>" \
  --apigee-x-proxy="weather-mcp-discovery" \
  --apigee-x-target-project="$PROJECT"
```

## Connecting AI clients to the API hub Remote MCP Server

AI coding assistants and agent frameworks that support remote HTTP MCP servers can query your API hub catalog directly via Google Cloud's managed API hub MCP endpoint (`https://apihub.googleapis.com/mcp`) using Application Default Credentials or an OAuth 2.0 access token.

## Cleanup

Delete the sample APIs (including versions, specs, and parsed operations) and the custom attribute:

```bash
./clean-up-apihub-mcp-and-skills-registry.sh
```
