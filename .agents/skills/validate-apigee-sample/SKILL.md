---
name: validate-apigee-sample
description: Validates one or more Apigee samples using zero-Node aft_lint.py, repository static checks, shell syntax checks, sanitization scanning, and a semantic Apigee security and performance review.
---

<!-- cspell:ignore addlicense aftlint cspell filemode guardrails nosniff shfmt shellcheck shlib -->

# Validate an Apigee Sample (Tier 1 Deterministic + Tier 2 Semantic)

Use this skill before committing or merging any sample changes in `apigee-samples`.

## Tier 1: Deterministic static checks (zero Node.js)

Run from the repository root:

```bash
# 1. Lint AFT YAML (and XML bundles if present)
python3 tools/aft-lint/aft_lint.py --strict --include-xml <sample-dir>

# 2. Check shell script syntax
bash -n <sample-dir>/*.sh <sample-dir>/test/*.sh

# 3. Verify executable bit in git index (must be 100755)
git ls-files -s <sample-dir>/*.sh <sample-dir>/test/*.sh

# 4. Verify root README and sample structure
./tools/pipeline-linter/check-readme.sh

# 5. Verify metadata catalog sync and documentation quality guardrails
python3 tools/catalog/build_catalog.py --check
python3 tools/catalog/check_docs_quality.py
```

Check every file in `<sample-dir>` for:

- Apache 2.0 license header on all `.sh`, `.py`, `.yaml`, `.yml`, `.js`, `.xml`, and `.java` files.
- Trailing newline at end of file.
- Zero internal Google paths, personal workstation paths, hardcoded project IDs, or real credentials.
- Zero `shlib/` imports or leftover `package.json` test lockfiles.

## Tier 2: Semantic Apigee security and performance review

Inspect the sample's `template.yaml`, `features/*.yaml` (or `apiproxy/`), and scripts for issues static checks cannot prove:

1. **Content-Type and parser-differential defense:** Verify JSON/XML extraction and threat-protection policies cannot be bypassed by sending an unexpected `Content-Type` header or duplicate JSON keys.
2. **Auth and SSRF hardening:** Verify all dynamic target URL segments or region/model parameters are allowlisted or regex-validated before outbound routing, and `OPTIONS` preflight paths do not bypass unintended routes.
3. **Fault handling:** Verify `DefaultFaultRule` (`alwaysEnforce: true`) sanitizes errors without masking intentional `RaiseFault` responses (guard with `fault.name != "RaiseFault"` or policy-specific failed flags where needed).
4. **Performance and NIO safety:** Verify MessageTemplate functions are preferred over Rhino JS, Rhino JS avoids blocking I/O and `.asJSON`/`.asXML`, and FlowHook/SharedFlow advice respects cardinality and streaming limits.
5. **Smoke test realism:** Confirm `test/smoke.sh` verifies both positive functionality and fail-closed negative cases, and `clean-up-*.sh` removes every provisioned resource idempotently.
6. **Documentation and UX consistency:** Confirm `README.md`, `metadata.yaml`, and `docs/cloudshell-tutorial.md` satisfy `.agents/rules/docs-guardrails.md` (single-source README, preserved YouTube links, constructive tone, factual compatibility note without complexity badges, valid tutorial paths).

## Reporting

Summarize results clearly across:
- Tier 1 deterministic output (`aft_lint.py`, syntax, file modes, license/sanitization)
- Tier 2 semantic findings (ordered by severity: Critical, High, Medium, Low) with exact file paths and minimal fixes
- Live verification status (deploy, smoke, redeploy, double cleanup)
