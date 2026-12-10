<!-- cspell:ignore aftlint guardrails mktemp shfmt shellcheck -->
# Verification Guardrails

Every new or modified sample must pass all four verification gates before merging into an integration or main branch.

## 1. Static analysis and linter gate (zero Node.js)

Run these commands from the repository root:

```bash
python3 tools/aft-lint/aft_lint.py --strict <sample-dir>
python3 tools/catalog/build_catalog.py --check
python3 tools/catalog/check_docs_quality.py
./tools/pipeline-linter/check-readme.sh
bash -n <sample-dir>/*.sh <sample-dir>/test/*.sh
```

Verify that:
- `aft_lint.py` reports `0 error(s)` and `0 warning(s)` (for XML bundles, also pass `--include-xml`).
- Every `.sh` file in git has executable mode `100755`.
- Every code/config file carries an Apache 2.0 header and ends with a trailing newline.

## 2. Automated smoke tests (`test/smoke.sh`)

Every deployable sample must include an executable `test/smoke.sh` using only `bash`, `curl`, and `jq`:

- Validate both happy paths and negative/security invariants (missing or invalid auth returns `401`/`403`, rate limit or threat protection triggers expected status, loopback proxies do not echo inbound probe headers, unknown paths return `404`).
- Handle `curl` connection failures safely without concatenating HTTP status codes (`STATUS=$(curl ... -w "%{http_code}" ... 2>"$ERR_FILE" || true); STATUS="${STATUS:-000}"`).
- Clean up all temporary files with `trap 'rm -f ...' EXIT`.

## 3. Live verification loop (clean-slate to clean-slate)

Before marking any Apigee X sample ready, execute the full 4-step lifecycle against a test Apigee organization:

1. **Clean deploy:** Run `./deploy-*.sh` (which must invoke `./test/smoke.sh` and exit 0).
2. **Idempotent redeploy:** Re-run `./deploy-*.sh` immediately without cleaning up first; it must succeed without duplicate-resource errors.
3. **Clean teardown:** Run `./clean-up-*.sh` and verify every proxy, API product, developer, app, KVM, and temporary resource created by the sample is deleted.
4. **Idempotent cleanup:** Re-run `./clean-up-*.sh` a second time; it must exit 0 cleanly when resources are already absent.

## 4. Sanitization gate

Before committing or pushing, confirm zero leaks across the diff:

- No internal repository paths, internal ticket/review links, or personal workstation home paths (`/Users/<user>`, `/home/<user>`).
- No hardcoded GCP project IDs, tokens, or real API keys in tracked files (`env.sh` must use placeholder values and `deploy-*.sh` must reject empty or placeholder values).
