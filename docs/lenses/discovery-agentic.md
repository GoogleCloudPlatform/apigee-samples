<!-- cspell:ignore apihub llms -->
# Discovery & Agentic Lens

Functional references for onboarding APIs into Apigee API hub, publishing developer portals, ingesting AWS and Azure API gateways via on-ramp plugins, connecting Vertex AI agents, and enabling AI coding assistants with Apigee Skills.

Agent index for this lens: [`llms-discovery-agentic.txt`](../llms-discovery-agentic.txt)

## Agent Discovery Assets

- [`llms.txt`](../llms.txt): Concise index of all active functional references (deprecated samples excluded).
- [`llms-full.txt`](../llms-full.txt): Full active reference dump with policy lists, scripts, and platform notes.
- [AI-Assisted Quickstart](../getting-started/ai-quickstart.md): Setup guide for Antigravity CLI (`agy`), Gemini CLI, Claude Code, Cursor, and Codex.

## Active Samples

<!-- BEGIN GENERATED CATALOG: discovery-agentic -->
| Sample | Format | Platform | Summary |
| --- | --- | --- | --- |
| [`adk-auto-insurance-agent`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/adk-auto-insurance-agent) | `xml-proxy` | Apigee X & Hybrid | Connects a Vertex AI Agent Development Kit (ADK) agent to APIs discovered through Apigee API hub. *(Advanced solution)* |
| [`apigee-agent-skills`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apigee-agent-skills) | `agent-skills` | Apigee X & Hybrid | Self-contained pack of 7 progressive-disclosure agentskills.io proxy skills (AFT authoring, deploy/ops, security, performance, AI Gateway, API hub, and skill-based proxy review with aft_lint.py). |
| [`apihub-mcp-and-skills-registry`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-mcp-and-skills-registry) | `cli-script` | Apigee X & Hybrid | Registers MCP tool servers (mcp-api) and agentic skill manifests in Apigee API hub with custom agentic taxonomy attributes and discovery search. |
| [`apihub-plugin-aws-apigateway`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-plugins/aws/apigateway) | `apihub-plugin` | Apigee X & Hybrid | Configures the built-in system-aws-apigateway plugin plus optional EventBridge real-time sync to Apigee API hub. |
| [`apihub-plugin-azure-apim-eventgrid`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-plugins/azure/apim) | `apihub-plugin` | Apigee X & Hybrid | Streams Azure APIM create/update/delete events into Apigee API hub via Event Grid and Workload Identity Federation. |
| [`apihub-plugin-azure-apim-integration`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-plugins/azure-apim) | `apihub-plugin` | Apigee X & Hybrid | Synchronizes Azure API Management metadata into Apigee API hub using Application Integration templates. |
| [`apihub-portal-publish`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-portal-publish) | `xml-proxy` | Apigee X & Hybrid | Onboards an unmanaged API into Apigee API hub, deploys a managed proxy, and publishes docs to an Apigee Integrated Developer Portal. |
| [`llm-function-calling`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-function-calling) | `aft-yaml` | Apigee X & Hybrid | Exposes a managed Apigee API proxy as a verified tool endpoint for Gemini function calling workflows. |
| [`llm-vertexai-agent`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/llm-vertexai-agent) | `aft-yaml` | Apigee X & Hybrid | Connects a Vertex AI Agent Builder agent to backend APIs governed and secured by an Apigee proxy. |
| [`mcp-proxy-governance`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/mcp-proxy-governance) | `aft-yaml` | Apigee X & Hybrid | Governs Model Context Protocol (MCP) tool access with ParsePayload, tiered API products, automatic tools/list filtering, and per-tool quotas. |
<!-- END GENERATED CATALOG: discovery-agentic -->
