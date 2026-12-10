<!-- cspell:ignore apigeecli apikey apiproducts jsonrpc parsepayload -->
# MCP Proxy Governance

This sample demonstrates how to govern a Model Context Protocol (MCP) server behind Apigee using Apigee Feature Templates (AFT) YAML, `ParsePayload` (`JSON-RPC-2.0` + `MCP`), `VerifyAPIKey`, tiered API products (`payloadOperationGroup`), automatic `tools/list` filtering, and independent per-tool quotas.

**Compatibility:** Supported on Apigee X and Apigee Hybrid 1.16.1+ (`server/discover` requires Apigee Hybrid 1.17.4+).

## What this sample demonstrates

- **MCP operation extraction:** `ParsePayload` (`PP-ParseMCP`) extracts JSON-RPC 2.0 MCP methods and tool names into `parsepayload.PP-ParseMCP.operation` (for example, `tools/list`, `tools/call/get_stock_price`, and `server/discover`).
- **Automatic `tools/list` filtering:** `mcp-governance-basic-product` authorizes `get_weather` and `get_stock_price`, while `mcp-governance-admin-product` adds `admin_reset`. When a client calls `tools/list`, Apigee automatically filters unauthorized tools out of the JSON-RPC response without custom filtering code.
- **Per-tool authorization and quotas:** `Quota` (`UseQuotaConfigInAPIProduct`) enforces separate rate limits per tool (`get_stock_price` at 2 requests/minute vs. `get_weather` at 10 requests/minute) on the same `/v1/samples/mcp-proxy-governance` endpoint.
- **Zero external backend:** Conditional flows return self-contained JSON-RPC 2.0 responses so you can deploy and verify the governance pattern in under 5 minutes.

## Prerequisites

1. An Apigee X or Apigee Hybrid (1.16.1+) organization and environment attached to an environment group.
2. `gcloud` CLI (with Apigee Feature Templates support), `curl`, and `jq`. (`apigeecli` is installed automatically if not present.)
3. IAM roles allowing proxy deployment, API product management, and developer app creation (`roles/apigee.admin` or equivalent).

## Quickstart with Cloud Shell

Launch the interactive Cloud Shell tutorial to walk through this sample step by step:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=mcp-proxy-governance/docs/cloudshell-tutorial.md)

## Quickstart

1. Edit `env.sh` with your Google Cloud project ID, Apigee environment group hostname, and Apigee environment name, then load it:

   ```bash
   source ./env.sh
   ```

2. Deploy the proxy, API products, developer apps, and run the smoke test suite:

   ```bash
   ./deploy-mcp-proxy-governance.sh
   ```

The script prints direct links to the Apigee Develop and Debug UI pages for `mcp-proxy-governance` and executes `./test/smoke.sh`, which verifies:

- Missing API key returns `401`.
- Basic app `tools/list` returns only `get_stock_price` and `get_weather` (`admin_reset` is stripped).
- Admin app `tools/list` returns all three tools.
- Basic app `tools/call/admin_reset` returns `401`, while Admin app returns `200`.
- Basic app `tools/call/get_stock_price` trips its 2/minute quota (`429`) while `tools/call/get_weather` continues returning `200`.

## Cleanup

Remove the developer apps, developer, API products, and proxy deployment:

```bash
./clean-up-mcp-proxy-governance.sh
```
