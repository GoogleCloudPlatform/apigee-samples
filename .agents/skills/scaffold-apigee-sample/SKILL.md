---
name: scaffold-apigee-sample
description: Scaffolds a new 5-minute single-concept Apigee functional-reference sample using AFT YAML, gcloud, zero-dependency bash smoke tests, and repo conventions.
---

<!-- cspell:ignore aftlint apihub defaultEndpoint guardrails infra mkdocs mktemp nosniff postClientFlow shfmt shellcheck -->

# Scaffold an Apigee Sample

Use this skill when creating a new sample directory in `GoogleCloudPlatform/apigee-samples`.

## Pre-flight scope check

Confirm the proposed sample fits the **5-minute functional-reference** rule:

- Demonstrates one focused Apigee proxy, policy, AI/MCP, API hub, or security capability.
- Deploys and tests in under 5 minutes without requiring Apigee Hybrid cluster/Helm setup or heavy multi-VPC Terraform infrastructure.
- Uses AFT YAML (`template.yaml` + `features/<slug>.yaml`) unless the sample specifically demonstrates a Shared Flow, JavaCallout JAR, or XML-only streaming property.

## Required directory layout

```text
<sample-slug>/
  README.md
  metadata.yaml
  docs/cloudshell-tutorial.md
  env.sh
  template.yaml
  features/<sample-slug>.yaml
  deploy-<sample-slug>.sh
  clean-up-<sample-slug>.sh
  test/smoke.sh
```

## Authoring checklist

1. **Apache 2.0 headers:** Include the standard Google LLC Apache 2.0 header in every `.yaml` and `.sh` file.
2. **BasePath convention (`EX-001`):** Set `basePath: /v1/samples/<sample-slug>` (or `/v2/samples/...` for v2 upgrades).
3. **AFT YAML hygiene:**
   - Quote XML-mapped booleans (`async: 'false'`, `continueOnError: 'false'`, `enabled: 'true'`).
   - Split request and response flows into separate `mode: Request` and `mode: Response` blocks.
   - Use explicit `endpoints:` instead of `defaultEndpoint` whenever `postClientFlow` is needed.
   - On loopback `NoRoute` proxies, set `AssignTo` `createNew: 'true'` on normal response `AssignMessage` policies so inbound headers are not reflected.
   - Include a `defaultFaultRule` (`alwaysEnforce: true`) that strips `Server`/`X-Powered-By`, sets `X-Content-Type-Options: nosniff` and `Cache-Control: no-store`, and avoids leaking stack traces.
4. **Deployment script (`deploy-<sample-slug>.sh`):**
   - Start with `#!/bin/bash` and `set -euo pipefail`.
   - Validate required env vars and reject unset or placeholder values.
   - Import via `gcloud apigee apis import --from-template` (staging in `mktemp -d` with `awk` if parameter substitution is needed) and deploy via `gcloud apigee apis deploy --override`, polling `gcloud apigee deployments describe` until `READY`.
   - Use `apigeecli` only for control-plane CRUD missing in `gcloud` (Products, Developers, Apps, KVMs, TargetServers), preferring ADC tokens with `gcloud auth print-access-token` fallback.
   - Run `"$SCRIPT_DIR/test/smoke.sh"` automatically at the end of deployment.
   - Print clickable Cloud Console links for Apigee Debug (`.../apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT}`) and Develop (`/develop/${REV}`).
5. **Cleanup script (`clean-up-<sample-slug>.sh`):**
   - Must be 100% idempotent (exiting 0 even when resources are already absent).
   - Delete in dependency order: Apps -> Developers -> API Products -> KVMs/TargetServers -> undeploy all active revisions -> delete proxy.
6. **Smoke tests (`test/smoke.sh`):**
   - Pure `bash`, `curl`, and `jq` (zero Node.js).
   - Verify both happy paths and negative/security cases (`401`/`403`/`404`, no header reflection on loopback, expected headers).
7. **README, Cloud Shell tutorial, and metadata (`README.md`, `docs/cloudshell-tutorial.md`, `metadata.yaml`):**
   - Follow `.agents/rules/docs-guardrails.md` (constructive Google Cloud tone, no emojis or em/en dashes, no internal maintainer jargon, no complexity badges).
   - Keep `README.md` concise and AI-CLI agnostic (plain 1-command deploy, smoke test, and cleanup), with a 1-line **Compatibility:** note near the top and `## Quickstart with Cloud Shell` pointing to `<sample-slug>/docs/cloudshell-tutorial.md`.
   - Use `scope: functional-reference` (or `multi-service` if external GCP infra is provisioned) and list factual prerequisites in `platforms.compatibility_note`.
   - Never create a duplicate markdown page under `docs/samples/`; `tools/catalog/mkdocs_samples_hook.py` renders `<sample-slug>/README.md` into `/samples/<id>/` automatically.
8. **Permissions and catalog sync:**
   - Run `chmod +x` and `git update-index --chmod=+x` on every `.sh` file.
   - Regenerate catalog artifacts with `python3 tools/catalog/build_catalog.py` and verify with `python3 tools/catalog/check_docs_quality.py`.

## Verification

Run the `validate-apigee-sample` skill and complete clean deploy, smoke test, idempotent redeploy, and double cleanup against a test Apigee org before proposing a commit.
