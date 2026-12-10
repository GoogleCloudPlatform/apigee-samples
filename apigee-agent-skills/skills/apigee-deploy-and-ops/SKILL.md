---
name: apigee-deploy-and-ops
description: Deploys Apigee proxies via gcloud apigee, manages control-plane entities (Products, Developers, Apps, KVMs, TargetServers, Shared Flows) with apigeecli, and surfaces Cloud Console Debug links.
---

<!-- cspell:ignore apihub envgroups llmopgrp opgrp -->

# Apigee Deployment and Control-Plane Operations

Use this skill when authenticating, deploying proxies, provisioning Apigee control-plane resources, or building zero-Node `deploy` and `clean-up` workflows.

## 1. Golden Path Tool Split

- **API Proxy import and deploy:** Use `gcloud apigee apis import --from-template` + `gcloud apigee apis deploy --override` + `gcloud apigee deployments describe` readiness polling.
- **Control-plane CRUD not yet in `gcloud apigee`:** Use `apigeecli` for API Products (`--opgrp` / `--llmopgrp`), Developers, Apps, KVMs, TargetServers, Keystores, Caches, and Shared Flows. Note: MCP API Products using `payloadOperationGroup` currently require direct Apigee Management REST calls (`POST` / `PUT /v1/organizations/$PROJECT/apiproducts`).
- **API catalog and portal automation:** Use `gcloud apihub` (or `apigeecli apihub` / `apigeecli apidocs` where needed).
- **Landing zone and Hybrid cluster infra:** Use Terraform (`cloud-foundation-fabric`) for GCP infra and Helm / Apigee Operator for Hybrid clusters (outside proxy workflows).

## 2. Authentication Best Practices

Prefer Application Default Credentials (ADC) when passing bearer tokens to third-party REST clients (`apigeecli`, `curl`) in Certificate-Based Access (CBA) environments, falling back cleanly to the active `gcloud` account token:

```bash
TOKEN="${APIGEE_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
fi
```

Never hardcode tokens, service account JSON keys, or project IDs in tracked scripts.

## 3. Idempotent Deploy and Cleanup Contract

1. **Validate inputs first:** Fail fast if `PROJECT`, `APIGEE_ENV`, `APIGEE_HOST`, or required commands (`gcloud`, `curl`, `jq`) are missing or still hold placeholder values.
2. **Wait for `READY`:** Poll `gcloud apigee deployments describe` until `state == READY` (aborting immediately on `ERROR` or `FAILED`).
3. **Make control-plane CRUD idempotent:** Check whether Products, Developers, Apps, KVMs, or TargetServers already exist before creating; update or reuse cleanly so re-running deploy succeeds without manual teardown.
4. **Print clickable Cloud Console deep links:** Always output:
   - `https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/debug?project=${PROJECT}`
   - `https://console.cloud.google.com/apigee/proxies/${PROXY_NAME}/develop/${REV}?project=${PROJECT}`
5. **Tear down in reverse dependency order:** Delete Apps -> Developers -> API Products -> KVMs / TargetServers -> undeploy all active revisions -> delete proxy or Shared Flow. Confirm cleanup exits `0` when run twice in a row.

## 4. `apigeecli` Quirks Reference

Read [references/apigeecli-crud.md](references/apigeecli-crud.md) for verified `apigeecli` edge cases (`apps get` array response, `kvms entries update` slash 404s, `res get` working-directory writes, and `--disable-check`).
