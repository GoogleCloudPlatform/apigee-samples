<!-- cspell:ignore apihub mcpTool openApiSpec updateMask -->
# API hub MCP Registry, Specs, and Managed Deployments Reference

Use these verified Apigee API hub REST and `gcloud apihub` patterns when registering MCP servers, OpenAPI specs, and managed Apigee proxy deployments.

## 1. Resource ID and API Quirks

- **Minimum ID length:** API hub resource IDs (`apiId`, `versionId`, `specId`, `deploymentId`, `apiOperationId`) require at least **4 characters** (use `v1-0-0`, not `v1`).
- **OpenAPI spec upload (`parsingMode: STRICT`):** `gcloud apihub apis versions specs create --contents` treats its argument as literal text rather than a file path. Upload OpenAPI files cleanly via REST `POST .../versions/{versionId}/specs?specId={specId}` with `contents.contents` set to base64-encoded YAML/JSON, `contents.mimeType: "application/yaml"`, `specType.enumValues.values: [{id: "openapi"}]`, and `parsingMode: "STRICT"`. On updates (`PATCH`), include `specType` in `updateMask`.
- **Eventual search consistency:** Immediately after creating APIs or operations, `:searchResources` may lag by a few seconds. Poll with a short retry loop in automated verification scripts.
- **Filtering `mcpTool` vs. HTTP operations:** When both an OpenAPI spec (`parsingMode: STRICT`) and native `mcpTool` operations are registered on the same API version, filter `.apiOperations | map(select(.details.mcpTool != null))` when asserting MCP tool annotations.

## 2. Registering an MCP Server (`apiStyle: mcp-api`)

```bash
APIHUB_BASE="https://apihub.googleapis.com/v1/projects/${PROJECT}/locations/${APIHUB_REGION}"

# Create MCP API resource (apiStyle: mcp-api)
curl -fsS -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "displayName": "Billing MCP Server",
    "description": "Governed billing MCP server exposed through Apigee.",
    "apiStyle": { "enumValues": { "values": [{ "id": "mcp-api" }] } }
  }' \
  "${APIHUB_BASE}/apis?apiId=billing-mcp-server"
```

## 3. Registering Native `mcpTool` Operations with Safety Annotations

Register each tool with `POST .../apis/{apiId}/versions/{versionId}/operations?api_operation_id={opId}`:

```json
{
  "details": {
    "description": "Issue a customer refund for an invoice.",
    "deprecated": false,
    "mcpTool": {
      "name": "issue_refund",
      "title": "Issue Refund",
      "description": "Issue a customer refund for an invoice.",
      "annotations": {
        "title": "Issue Refund",
        "readOnlyHint": false,
        "destructiveHint": true,
        "idempotentHint": false,
        "openWorldHint": false
      },
      "inputSchema": {
        "jsonSchema": {
          "type": "object",
          "properties": {
            "invoice_id": { "type": "string" },
            "amount": { "type": "number" }
          },
          "required": ["invoice_id", "amount"]
        }
      },
      "outputSchema": {
        "jsonSchema": {
          "type": "object",
          "properties": {
            "refund_id": { "type": "string" },
            "status": { "type": "string" }
          }
        }
      }
    }
  }
}
```

For read-only tools (`list_invoices`, `get_balance`), set `"readOnlyHint": true` and `"destructiveHint": false`.

## 4. Creating and Linking a Managed Apigee Deployment

1. Create a managed Deployment pointing to the live Apigee proxy endpoint (`POST ${APIHUB_BASE}/deployments?deploymentId=billing-mcp-prod`):

```json
{
  "displayName": "Billing MCP Apigee Proxy",
  "description": "Managed Apigee deployment enforcing MCP per-tool RBAC and quotas.",
  "deploymentType": {
    "enumValues": { "values": [{ "id": "apigee" }] }
  },
  "resourceUri": "https://eval.example.com/v1/billing/mcp",
  "endpoints": ["https://eval.example.com/v1/billing/mcp"],
  "environment": {
    "enumValues": { "values": [{ "id": "development" }] }
  }
}
```

2. Link the deployment to the API version (`PATCH ${APIHUB_BASE}/apis/{apiId}/versions/{versionId}?updateMask=deployments`):

```json
{
  "deployments": [
    "projects/PROJECT_ID/locations/REGION/deployments/billing-mcp-prod"
  ]
}
```

3. Tear down in reverse order: delete the API with `?force=true` (removes versions, specs, and operations), then delete the Deployment resource and any custom attributes.
