<!--
 Copyright 2026 Google LLC

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

      http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
-->
<!-- cspell:ignore apigeecli apikey apiproducts jsonrpc parsepayload -->
# MCP Proxy Governance

---
This tutorial walks through deploying an Apigee Feature Template proxy that governs Model Context Protocol (MCP) tool calls using `ParsePayload`, tiered API Products (`payloadOperationGroup`), automatic `tools/list` filtering, and per-tool quotas.

---

## Configure the environment

Ensure your active Google Cloud account is selected in Cloud Shell:

```sh
gcloud auth login
```

Change to the `mcp-proxy-governance` directory:

```sh
cd mcp-proxy-governance
```

Open `env.sh` and set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`:

Click <walkthrough-editor-open-file filePath="mcp-proxy-governance/env.sh">here</walkthrough-editor-open-file> to edit `env.sh`.

Source the environment file:

```sh
source ./env.sh
```

---

## Deploy and verify

Import and deploy the `mcp-proxy-governance` proxy, provision the Basic and Admin API Products, developer, and apps, and run the automated smoke tests:

```sh
./deploy-mcp-proxy-governance.sh
```

You can also inspect the AFT YAML files directly:

- <walkthrough-editor-open-file filePath="mcp-proxy-governance/template.yaml">template.yaml</walkthrough-editor-open-file>
- <walkthrough-editor-open-file filePath="mcp-proxy-governance/features/mcp-proxy-governance.yaml">features/mcp-proxy-governance.yaml</walkthrough-editor-open-file>

The automated smoke test suite verifies missing-key rejection (`401`), automatic `tools/list` filtering for Basic vs. Admin apps, per-tool authorization on `admin_reset`, and independent per-tool quotas for `get_stock_price` vs. `get_weather`.

---

## Summary

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and verified MCP tool governance, automatic `tools/list` filtering, and per-tool rate limiting in Apigee.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Remove the developer apps, developer, API products, and proxy deployment:

```bash
./clean-up-mcp-proxy-governance.sh
```
