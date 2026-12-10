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
<!-- cspell:ignore agentskills apihub apiproxy mcpTool -->
# API hub MCP and Agentic Skills Registry

---
This tutorial registers a custom agentic capability taxonomy, an `mcp-api` tool server with native `mcpTool` schemas, and an agentic skill entry in Apigee API hub using `gcloud apihub` and the API hub REST API.

---

## Configure the environment

Ensure your active Google Cloud account is selected in Cloud Shell:

```sh
gcloud auth login
```

Change to the `apihub-mcp-and-skills-registry` directory:

```sh
cd apihub-mcp-and-skills-registry
```

Open `env.sh` and set `PROJECT` and `APIHUB_REGION`:

Click <walkthrough-editor-open-file filePath="apihub-mcp-and-skills-registry/env.sh">here</walkthrough-editor-open-file> to edit `env.sh`.

Source the environment file:

```sh
source ./env.sh
```

---

## Register and discover MCP servers and skills

Run the deployment script to create the custom attribute, register `sample-weather-mcp-server` and `sample-apigee-review-skill`, upload the OpenAPI spec and native `mcpTool` operations, and verify discovery search:

```sh
./deploy-apihub-mcp-and-skills-registry.sh
```

Inspect the sample OpenAPI spec and MCP composition file:

- <walkthrough-editor-open-file filePath="apihub-mcp-and-skills-registry/specs/weather-tools-openapi.yaml">specs/weather-tools-openapi.yaml</walkthrough-editor-open-file>
- <walkthrough-editor-open-file filePath="apihub-mcp-and-skills-registry/specs/mcp-tools-compose-example.yaml">specs/mcp-tools-compose-example.yaml</walkthrough-editor-open-file>

---

## Summary

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have registered and queried MCP tool servers and agentic skills in Apigee API hub.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Delete the sample APIs, versions, specs, operations, and custom attribute from API hub:

```bash
./clean-up-apihub-mcp-and-skills-registry.sh
```
