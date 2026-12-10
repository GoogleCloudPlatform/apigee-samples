<!-- cspell:ignore apihub -->
# Discovery & Agentic

Examples for cataloging APIs, MCP tool servers, and agentic skills in Apigee API hub, governing MCP tool access behind Apigee proxies, publishing developer portals, ingesting AWS and Azure API gateways, and equipping coding assistants with portable Apigee Agent Skills.

## Key Capabilities Covered

<div class="grid cards" markdown>

-   **MCP Proxy Governance**

    ---

    Extract MCP JSON-RPC 2.0 tool operations with `ParsePayload`, filter `tools/list` responses per API Product automatically, and enforce independent per-tool quotas.

    [View `mcp-proxy-governance`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/mcp-proxy-governance)

-   **API hub MCP & Skills Registry**

    ---

    Register `mcp-api` servers with native `mcpTool` schemas and safety annotations, classify agentic assets with custom attributes, and discover tools and skills via API hub search.

    [View `apihub-mcp-and-skills-registry`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-mcp-and-skills-registry)

-   **Portable Apigee Agent Skills**

    ---

    Install 7 standalone `agentskills.io` skills (AFT authoring, deploy/ops, security, performance, AI Gateway, API hub, and automated proxy review) into your coding assistant.

    [View `apigee-agent-skills`](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apigee-agent-skills)

-   **Multi-Gateway API hub Plugins**

    ---

    Ingest API metadata from AWS API Gateway and Azure API Management into Apigee API hub for unified governance and discovery across clouds.

    [Browse API hub plugins](https://github.com/GoogleCloudPlatform/apigee-samples/tree/main/apihub-plugins)

</div>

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
