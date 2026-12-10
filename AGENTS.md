<!-- cspell:ignore agy aftlint cspell frontmatter guardrails llms megalinter mkdocs shfmt shellcheck subbranch subbranches -->
# AI Agent Instructions for `GoogleCloudPlatform/apigee-samples`

This repository provides clean, live-verified **5-minute functional references** for Apigee X and Apigee Hybrid. Each sample demonstrates a focused Apigee capability idiomatically so human practitioners can deploy and understand it quickly and AI agents can read 2 to 3 verified references to synthesize bespoke proxies cleanly.

## Scope and boundaries

- **5-minute functional references only:** Keep every sample focused, self-contained, and deployable in minutes. Heavy multi-component solutions (Apigee Hybrid cluster installs, multi-VPC landing zones, full multi-service apps) belong in Apigee DevRel, `cloud-foundation-fabric`, or dedicated solution repositories, not here.
- **No Hybrid cluster or Helm ops:** Proxy samples should work on both Apigee X and Apigee Hybrid wherever possible. When a policy or mode is Apigee X only or requires a minimum version, state it in a 1-line compatibility note in the sample's `README.md` (and `metadata.yaml` once present).
- **Strict separation of maintainer vs. customer instructions:** This root `AGENTS.md`, `GEMINI.md`, `.agents/rules/`, and `.agents/skills/` are **Layer A** (repository maintenance and interactive Cloud Shell execution inside `apigee-samples`). Customer-installable Apigee skills live in their own self-contained sample directory (`apigee-agent-skills/`) and must never import repo-specific conventions.

## Always-on rules

Read and enforce all four rule files before modifying any sample or documentation:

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
# 1. Lint AFT YAML templates and features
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
