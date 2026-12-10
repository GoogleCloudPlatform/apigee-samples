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
<!-- cspell:ignore apigeecli apikey apiproducts chatcmpl jsonpath llmopgrp -->
# LLM Proxy Mode and Prompt Token Limits

---
This tutorial walks through deploying an Apigee X proxy configured with native `ProxyOperationMode=LLM`, `PromptTokenLimit` burst protection, per-user `LLMTokenQuota`, and OpenAI-formatted `LLMResponse` error handling.

---

## Configure the environment

Ensure your active Google Cloud account is selected in Cloud Shell:

```sh
gcloud auth login
```

Change to the `llm-proxy-mode-and-prompt-limits` directory:

```sh
cd llm-proxy-mode-and-prompt-limits
```

Open `env.sh` and set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`:

Click <walkthrough-editor-open-file filePath="llm-proxy-mode-and-prompt-limits/env.sh">here</walkthrough-editor-open-file> to edit `env.sh`.

Source the environment file:

```sh
source ./env.sh
```

---

## Deploy and verify

Import and deploy `llm-proxy-mode-and-prompt-limits`, create the LLM API Product, developer, and app, and execute the smoke tests:

```sh
./deploy-llm-proxy-mode.sh
```

Inspect the proxy template and feature configuration directly:

- <walkthrough-editor-open-file filePath="llm-proxy-mode-and-prompt-limits/template.yaml">template.yaml</walkthrough-editor-open-file>
- <walkthrough-editor-open-file filePath="llm-proxy-mode-and-prompt-limits/features/llm-proxy-mode.yaml">features/llm-proxy-mode.yaml</walkthrough-editor-open-file>

The smoke test suite confirms OpenAI-formatted `401` and `429` error envelopes, prompt burst rejection via `PromptTokenLimit`, and per-user counter isolation via `LLMTokenQuota`.

---

## Summary

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and verified native LLM proxy mode, prompt token burst limits, and per-user token quotas in Apigee X.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Remove the developer app, developer, API product, and proxy deployment:

```bash
./clean-up-llm-proxy-mode.sh
```
