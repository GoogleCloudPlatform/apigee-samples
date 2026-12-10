<!-- cspell:ignore agentskills apihub mcpTool -->
# API Hub & Discovery

Guides for centralizing API and agent catalogs in Apigee API hub, publishing interactive developer portals for API consumers, registering MCP tool servers and skills for agentic discovery, and synchronizing multi-gateway inventories from AWS and Azure.

## Two Discovery Surfaces in One Catalog

<div class="grid cards" markdown>

-   **Consumer & Ecosystem Discovery**

    ---

    Onboard unmanaged APIs into API hub, add managed Apigee proxies, and publish testable documentation to an Apigee Integrated Developer Portal so app developers can discover and subscribe to API Products.

    [Open `apihub-portal-publish`](../samples/apihub-portal-publish.md)

-   **Agentic Discovery (MCP & Skills)**

    ---

    Register `mcp-api` servers with native `mcpTool` JSON schemas and safety annotations, classify agentic assets with custom taxonomy attributes, and query them through API hub search and the Remote MCP Server.

    [Open `apihub-mcp-and-skills-registry`](../samples/apihub-mcp-and-skills-registry.md)

-   **Multi-Gateway Inventory (AWS & Azure)**

    ---

    Synchronize API metadata and real-time control-plane changes from AWS API Gateway and Azure API Management into API hub using Workload Identity Federation and built-in on-ramp plugins.

    [AWS API Gateway](../samples/apihub-plugin-aws-apigateway.md) · [Azure APIM (Event Grid)](../samples/apihub-plugin-azure-apim-eventgrid.md) · [Azure APIM (Integration)](../samples/apihub-plugin-azure-apim-integration.md)

-   **Governed MCP Tools & Agent Skills**

    ---

    Pair API hub discovery with runtime per-tool MCP governance (`ParsePayload` + automatic `tools/list` filtering) and install 7 portable `agentskills.io` Apigee skills into your coding assistant.

    [Open `mcp-proxy-governance`](../samples/mcp-proxy-governance.md) · [Open `apigee-agent-skills`](../samples/apigee-agent-skills.md)

</div>

<!-- BEGIN TRACK CTA: api-hub-discovery -->
<div class="apigee-track-cta">
  <div>
    <strong>Explore all 7 API Hub & Discovery samples</strong>
    <p>Filter by policy name, authoring format, or platform compatibility in the Sample Explorer.</p>
  </div>
  <a class="apigee-btn-primary" href="../../samples/?track=api-hub-discovery">Open API Hub & Discovery in Sample Explorer</a>
</div>
<!-- END TRACK CTA: api-hub-discovery -->
