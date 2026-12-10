<!-- cspell:ignore apigeecli apikey apiproducts chatcmpl jsonpath llmopgrp -->
# LLM Proxy Mode and Prompt Token Limits

This sample demonstrates Apigee's native LLM proxy operation mode (`proxyOperationMode: LLM`), `PromptTokenLimit` burst protection, per-user `LLMTokenQuota` enforcement using API product LLM quota configuration, and provider-native `LLMResponse` error formatting via `AssignMessage`.

**Compatibility:** `PromptTokenLimit` and `LLMTokenQuota` are supported on Apigee X and Apigee Hybrid 1.16.1+. `ProxyOperationMode=LLM` and `AssignMessage` `<LLMResponse>` formatting are Apigee X only.

## What this sample demonstrates

- **Native LLM response formatting (`ProxyOperationMode=LLM`):** Declares `proxyOperationMode: { value: LLM }` in `template.yaml` (with `defaultFormat="OPENAI_CHAT_COMPLETIONS"` applied on import) and uses `<LLMResponse>` inside `FaultRules` so policy blocks return valid OpenAI Chat Completions error JSON (`error.type`, `error.code`, `error.message`) instead of generic Apigee fault payloads.
- **Prompt burst protection (`PromptTokenLimit`):** Extracts the latest message with `{jsonPath('$.messages[-1].content',request.content,true)}` and enforces a sliding-window token limit (`UseEffectiveCount: true`, `Rate: 30pm`) before the request consumes backend capacity.
- **Per-user token quotas (`LLMTokenQuota`):** Enforces a 50-token/minute quota per `x-user-id` using `EnforceOnly` on the request path and `CountOnly` on the response path, replacing legacy custom quota patterns with Apigee's native `LLMTokenQuota` policy.
- **Zero external backend:** Serves a simulated OpenAI Chat Completions payload (`total_tokens: 30`) so you can deploy and verify the full lifecycle in under 5 minutes without configuring external model keys. To connect a live model, replace the `no-target` route with a target endpoint pointing to Vertex AI (`https://aiplatform.googleapis.com/v1/projects/<PROJECT>/locations/global/endpoints/openapi/chat/completions`) or OpenAI (`https://api.openai.com/v1/chat/completions`).

## Prerequisites

1. An Apigee X organization and environment attached to an environment group.
2. `gcloud` CLI (with Apigee Feature Templates support), `curl`, and `jq`. (`apigeecli` is installed automatically if not present.)
3. IAM roles allowing proxy deployment, API product management, and developer app creation (`roles/apigee.admin` or equivalent).

## Quickstart with Cloud Shell

Launch the interactive Cloud Shell tutorial to walk through this sample step by step:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=llm-proxy-mode-and-prompt-limits/docs/cloudshell-tutorial.md)

## Quickstart

1. Edit `env.sh` with your Google Cloud project ID, Apigee environment group hostname, and Apigee environment name, then load it:

   ```bash
   source ./env.sh
   ```

2. Deploy the proxy, API product, developer app, and run the smoke test suite:

   ```bash
   ./deploy-llm-proxy-mode.sh
   ```

The smoke test (`./test/smoke.sh`) verifies:

- Missing API key returns HTTP `401` in OpenAI `authentication_error` / `invalid_api_key` JSON.
- A short prompt succeeds with HTTP `200`.
- An oversized prompt triggers `PromptTokenLimit` (`429`) in OpenAI `rate_limit_error` / `rate_limit_exceeded` JSON.
- Repeated requests for user A exceed the 50-token/minute `LLMTokenQuota` (`429`) in OpenAI `rate_limit_error` / `rate_limit_exceeded` JSON.
- A separate user B continues receiving HTTP `200`, confirming per-user counter isolation.

## Cleanup

Remove the developer app, developer, API product, and proxy deployment:

```bash
./clean-up-llm-proxy-mode.sh
```
