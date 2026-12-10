---
name: apigee-sample-runner
description: Interactive Cloud Shell and terminal companion that guides users through configuring env.sh, deploying an Apigee sample, inspecting live Apigee Debug traces, running smoke tests, and cleaning up resources.
---

<!-- cspell:ignore agy aftlint apihub guardrails -->

# Apigee Sample Runner (Interactive Companion)

Use this skill when a user asks to run, try out, debug, or clean up any sample in `apigee-samples` (especially inside Cloud Shell via Antigravity CLI `agy`, Gemini CLI `gemini`, Claude Code, Cursor, or Codex).

## Interactive workflow

1. **Orient the user:**
   - Identify the target sample directory and summarize in 2 sentences what the sample demonstrates, its Apigee X vs. Hybrid compatibility note, and what GCP/Apigee resources it will create.
2. **Configure environment (`env.sh`) without committing secrets:**
   - Inspect `<sample-dir>/env.sh` to see required variables (`PROJECT`, `APIGEE_ENV`, `APIGEE_HOST`, and any sample-specific vars such as `REGION` or `MODEL_ARMOR_TEMPLATE_ID`).
   - Help the user discover their current `gcloud` project (`gcloud config get-value project`), Apigee environments (`gcloud apigee environments list`), and environment-group hostnames (`gcloud apigee envgroups list`) using read-only commands.
   - Ask the user to confirm the target project, environment, and hostname before running any mutating deploy script.
3. **Deploy and verify:**
   - Source `env.sh` (or export confirmed env vars in the command) and run `./deploy-*.sh`.
   - Surface the printed **Proxy URL**, **Apigee Debug** deep link (`https://console.cloud.google.com/apigee/proxies/<proxy>/debug?project=<project>`), and **Apigee Develop** deep link so the user can inspect live policy execution in Cloud Console.
   - Run `./test/smoke.sh` (if not already invoked by deploy) and summarize each passed or failed check.
4. **Debug failures cleanly:**
   - If `gcloud apigee apis import --from-template` fails with a generic parse error, run `python3 tools/aft-lint/aft_lint.py <sample-dir>` and inspect `--verbosity=debug` output to pinpoint the exact YAML field.
   - If runtime requests return unexpected HTTP statuses, guide the user to open the Apigee Debug deep link or inspect a DebugSession trace and explain the failing policy step in plain language.
5. **Offer cleanup:**
   - Remind the user to run `./clean-up-*.sh` when finished so no stray proxies, products, apps, or billable backend services remain in their project. Confirm before running destructive cleanup commands.
