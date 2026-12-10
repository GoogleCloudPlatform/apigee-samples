---
name: migrate-sample-to-aft
description: Migrates a legacy XML, Maven, or Node.js apickli sample in apigee-samples to Apigee Feature Templates (AFT YAML), gcloud deployment, and zero-dependency bash smoke tests.
---

<!-- cspell:ignore aftlint apickli defaultEndpoint guardrails mktemp postClientFlow shfmt shellcheck shlib -->

# Migrate a Legacy Sample to AFT YAML and `gcloud`

Use this skill when modernizing an existing XML proxy or retiring legacy `package.json` / `apickli` / Maven deploy scripts in `apigee-samples`.

## When NOT to migrate to AFT YAML

Keep standard XML bundles (while still removing npm test/lint dependencies and adding `test/smoke.sh`) if the sample relies on:

- Shared Flows (`sharedflowbundle/`)
- JavaCallout compiled JARs (`apiproxy/resources/java/*.jar`)
- `HTTPProxyConnection.Properties` streaming settings unsupported by `gcloud` AFT

## Migration workflow

1. **Audit the existing sample:**
   - Read `env.sh`, `deploy-*.sh`, `clean-up-*.sh`, `apiproxy/`, and any `test/` or `package.json` files.
   - Preserve existing `env.sh` variable names, `basePath` (`/v1/samples/...`), and script filenames so existing user workflows stay compatible.
2. **Convert `apiproxy/` XML to `template.yaml` + `features/<name>.yaml`:**
   - Map `ProxyEndpoint` routes and `basePath` into `template.yaml` (or into the feature's `endpoints:` list when `postClientFlow` is required).
   - Split dual Request/Response flows into distinct `mode: Request` and `mode: Response` entries.
   - Fix any latent security or performance defects discovered during migration (`createNew: 'true'` on loopback `AssignMessage`, fail-closed auth, hardened fault headers, `timeLimit <= 200` on JS policies, no `.asJSON`/`.asXML`).
   - Delete the replaced `apiproxy/` XML directory.
3. **Modernize deploy and cleanup scripts:**
   - Replace `apigeecli apis create bundle` / Maven proxy deploy with `gcloud apigee apis import --from-template` + `gcloud apigee apis deploy --override` + `READY` polling.
   - If parameters in `template.yaml` or `features/` must be substituted at deploy time, stage into `mktemp -d` and substitute with `awk` (never edit tracked files in place).
   - Remove any `npm install`, `npm test`, `apickli`, or `shlib/utils.sh` references.
   - Print clickable Cloud Console Debug and Develop deep links after deploy.
4. **Replace Node.js tests with `test/smoke.sh`:**
   - Port every behavioral assertion from legacy Cucumber/apickli `.feature` files into pure `bash` + `curl` + `jq`.
   - Delete `package.json`, `package-lock.json`, and `test/integration/` Node scaffolding (keep `package.json` only for actual backend demo apps such as Cloud Run/Functions services).
5. **Update docs, tutorials, metadata, and permissions:**
   - Follow `.agents/rules/docs-guardrails.md` (constructive tone, consistent `Cloud Shell` spelling, `## Quickstart with Cloud Shell` heading, no emojis/em-dashes/filler).
   - Update `README.md` and `docs/cloudshell-tutorial.md` with accurate prerequisites (no retired `npm`/`apickli`/`shlib` references), a 1-line X vs. Hybrid compatibility note, valid `<walkthrough-editor-open-file>` paths, and clean deploy/smoke/cleanup commands.
   - Preserve any existing YouTube walkthrough links in `README.md` (with descriptive alt text, never `Alt text`) and keep `video_url` synced in `metadata.yaml`.
   - Regenerate catalog artifacts (`python3 tools/catalog/build_catalog.py`) and run `chmod +x` + `git update-index --chmod=+x` on all `.sh` scripts.
6. **Verify end-to-end:**
   - Run `python3 tools/aft-lint/aft_lint.py --strict <sample-dir>`, `python3 tools/catalog/build_catalog.py --check`, and `python3 tools/catalog/check_docs_quality.py`.
   - Run clean deploy, `test/smoke.sh`, idempotent redeploy, and double cleanup on a live Apigee org.
