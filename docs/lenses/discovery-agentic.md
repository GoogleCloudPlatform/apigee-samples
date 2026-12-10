<!-- cspell:ignore apihub -->
# Discovery & Agentic

Guides for cataloging APIs, MCP tool servers, and agentic skills in Apigee API hub, governing MCP tool access behind Apigee proxies, publishing developer portals, ingesting AWS and Azure API gateways, and equipping coding assistants with portable Apigee Agent Skills.

## Key Capabilities Covered

<div class="grid cards" markdown>

-   **MCP Proxy Governance**

    ---

    Extract MCP JSON-RPC 2.0 tool operations with `ParsePayload`, filter `tools/list` responses per API Product automatically, and enforce independent per-tool quotas.

    [Open `mcp-proxy-governance`](../samples/mcp-proxy-governance.md)

-   **API hub MCP & Skills Registry**

    ---

    Register `mcp-api` servers with native `mcpTool` schemas and safety annotations, classify agentic assets with custom attributes, and discover tools and skills via API hub search.

    [Open `apihub-mcp-and-skills-registry`](../samples/apihub-mcp-and-skills-registry.md)

-   **Portable Apigee Agent Skills**

    ---

    Install 7 standalone `agentskills.io` skills (AFT authoring, deploy/ops, security, performance, AI Gateway, API hub, and automated proxy review) into your coding assistant.

    [Open `apigee-agent-skills`](../samples/apigee-agent-skills.md)

-   **Multi-Gateway API hub Plugins**

    ---

    Ingest API metadata from AWS API Gateway and Azure API Management into Apigee API hub for unified governance and discovery across clouds.

    [AWS API Gateway](../samples/apihub-plugin-aws-apigateway.md) · [Azure APIM (Event Grid)](../samples/apihub-plugin-azure-apim-eventgrid.md) · [Azure APIM (Integration)](../samples/apihub-plugin-azure-apim-integration.md)

</div>

## Developer Portals & Agent Workflows

- **API onboarding and portal publishing:** Onboard an unmanaged API into API hub, add Apigee management, and publish interactive docs to an Integrated Developer Portal in [`apihub-portal-publish`](../samples/apihub-portal-publish.md).
- **Managed tools for Gemini and Vertex AI agents:** Govern tool calls behind Apigee proxies in [`llm-function-calling`](../samples/llm-function-calling.md) and [`llm-vertexai-agent`](../samples/llm-vertexai-agent.md).

<!-- BEGIN TRACK CTA: discovery-agentic -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 10 Discovery and Agentic samples</strong>
    <p>Filter by policy name, authoring format, or Apigee X and Apigee Hybrid support in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=discovery-agentic">Open Discovery and Agentic in Sample Explorer</a>
</div>
<!-- END TRACK CTA: discovery-agentic -->
