<!-- cspell:ignore agy aftlint cspell frontmatter guardrails llms megalinter mkdocs shfmt shellcheck subbranch subbranches -->
# AI Agent Instructions for `GoogleCloudPlatform/apigee-samples`

This repository provides clean, live-verified **5-minute functional references** for Apigee X and Apigee Hybrid. Each sample demonstrates a focused Apigee capability idiomatically so human practitioners can deploy and understand it quickly and AI agents can read 2 to 3 verified references to synthesize bespoke proxies cleanly.

## Working Mode Router (Read First)

Determine which workflow the user is asking for before loading rules or running checks:

- **Mode 1: Building, auditing, or migrating a custom customer proxy (AI Quickstart workflow)**
  1. Load the portable engineering skills in `apigee-agent-skills/skills/*/SKILL.md` (`apigee-aft-authoring`, `apigee-security-engineering`, `apigee-performance-engineering`, `apigee-ai-gateway`, `apigee-apihub-integration`, `apigee-deploy-and-ops`, `apigee-proxy-review`).
  2. Scan `docs/llms.txt` or `docs/assets/catalog.json` to pick 2 to 3 relevant functional-reference samples and read their source files (`<sample-id>/README.md`, `template.yaml`, `features/*.yaml`). Note: relative links like `../samples/<id>.md` inside `docs/lenses/*.md` are MkDocs build-time virtual pages that map directly to `<id>/README.md` on disk.
  3. Validate generated or patched proxies offline with `python3 tools/aft-lint/aft_lint.py --skip-ex001 --include-xml --strict <target-dir>` (skip repo-only maintainer rules such as `/v<N>/samples/` `EX-001`, `metadata.yaml`, and `build_catalog.py`).
- **Mode 2: Maintaining or contributing samples inside `apigee-samples`**
  1. Enforce all four always-on rule files under `.agents/rules/` and load the matching maintainer skill under `.agents/skills/`.
  2. Run the full repository verification suite (`aft_lint.py --strict .`, `build_catalog.py --check`, `check_docs_quality.py`, unit tests, and `check-readme.sh`).
- **Mode 3: Exploring or running an existing sample in Cloud Shell**
  1. Load `.agents/skills/apigee-sample-runner/SKILL.md` and consult `docs/llms.txt` to locate the target sample.

## Scope and boundaries

- **5-minute functional references only:** Keep every sample focused, self-contained, and deployable in minutes. Heavy multi-component solutions (Apigee Hybrid cluster installs, multi-VPC landing zones, full multi-service apps) belong in Apigee DevRel, `cloud-foundation-fabric`, or dedicated solution repositories, not here.
- **No Hybrid cluster or Helm ops:** Proxy samples should work on both Apigee X and Apigee Hybrid wherever possible. When a policy or mode is Apigee X only or requires a minimum version, state it in a 1-line compatibility note in the sample's `README.md` and `metadata.yaml`.
- **Strict separation of maintainer vs. customer instructions:** This root `AGENTS.md`, `GEMINI.md`, `.agents/rules/`, and `.agents/skills/` govern repository maintenance and interactive Cloud Shell execution inside `apigee-samples`. Customer-installable Apigee skills live in their own self-contained sample directory (`apigee-agent-skills/`) and must never import repo-specific conventions.

## Always-on maintainer rules (Mode 2)

Read and enforce all four rule files before modifying any sample or documentation in this repository:

1. [Repository Guardrails](.agents/rules/repo-guardrails.md) (zero Node.js test dependencies, self-contained samples, Apache 2.0 headers, executable script modes, approval gates)
2. [Apigee Proxy Guardrails](.agents/rules/apigee-proxy-guardrails.md) (AFT YAML + `gcloud` defaults, Shared Flows vs. AFT boundary, 5-rung custom code ladder, runtime security and performance baselines)
3. [Verification Guardrails](.agents/rules/verification-guardrails.md) (`aft_lint.py`, zero-dependency `test/smoke.sh`, clean-slate live verification, sanitization checks)
4. [Documentation Guardrails](.agents/rules/docs-guardrails.md) (customer-first Google Cloud tone, single-source sample rendering, 4-tab portal architecture, preserved YouTube links, Cloud Shell tutorial hygiene)

## Available maintainer skills

Load the relevant skill from `.agents/skills/` when performing these workflows:

- `.agents/skills/scaffold-apigee-sample/SKILL.md`: Create a new 5-minute functional-reference sample from scratch.
- `.agents/skills/migrate-sample-to-aft/SKILL.md`: Migrate an existing XML or legacy npm sample to AFT YAML, `gcloud`, and `test/smoke.sh`.
- `.agents/skills/validate-apigee-sample/SKILL.md`: Run `tools/aft-lint/aft_lint.py`, repo static checks, and semantic security/performance review.
- `.agents/skills/apigee-sample-runner/SKILL.md`: Guide a user interactively through configuring `env.sh`, deploying, inspecting Apigee Debug traces, testing, and cleaning up a sample in Cloud Shell.

## Catalog and quick verification commands

Active sample metadata is indexed in `docs/assets/catalog.json` and `docs/llms.txt` (generated from each sample's `metadata.yaml` via `python3 tools/catalog/build_catalog.py`).

```bash
# 1. Lint AFT YAML templates and features (use --skip-ex001 for external customer proxies)
python3 tools/aft-lint/aft_lint.py --strict .

# 2. Verify metadata catalog, generated indexes, and documentation quality rules
python3 tools/catalog/build_catalog.py --check
python3 tools/catalog/check_docs_quality.py

# 3. Run unit tests
python3 -m unittest discover -s tools/aft-lint -p 'test_*.py'
python3 -m unittest discover -s tools/catalog -p 'test_*.py'

# 4. Verify root README and sample structure
./tools/pipeline-linter/check-readme.sh
```
