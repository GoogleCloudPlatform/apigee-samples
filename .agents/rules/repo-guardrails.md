<!-- cspell:ignore addlicense apigeelint cspell filemode guardrails megalinter secretlint shfmt shellcheck -->
# Repository Guardrails

These rules apply unconditionally to every change inside `GoogleCloudPlatform/apigee-samples`.

1. **Zero new Node.js test or lint dependencies:** Never add `package.json`, `package-lock.json`, `apickli`, Cucumber, or npm-based linters to samples or tooling. Smoke tests use pure `bash`, `curl`, and `jq`. Static checks use Python 3 (`tools/aft-lint/aft_lint.py`) or existing Go/shell tooling.
2. **100% self-contained samples:** Every sample directory must own its own `env.sh`, `deploy-*.sh`, `clean-up-*.sh`, `test/smoke.sh`, and `README.md`. Never source shared helper scripts from parent directories.
3. **5-minute single-concept functional references:** Keep each sample focused on one clear Apigee capability with clean, idiomatic configuration and minimal prerequisites. Route heavy multi-component infra or Hybrid cluster operations to external solution repositories.
4. **Apache 2.0 license headers:** Every new or edited `.sh`, `.py`, `.yaml`, `.yml`, `.js`, `.go`, `.java`, `.xml`, and `.css` file must carry the standard Google LLC Apache 2.0 header so `tools/pipeline-linter/check-license.sh` (`addlicense`) passes.
5. **Executable script permissions (`100755`):** Local git clones with `core.filemode = false` can commit new `.sh` files as `100644`, failing MegaLinter `BASH_EXEC`. Always run `chmod +x <script.sh>` and `git update-index --chmod=+x <script.sh>` before committing.
6. **Shell, YAML, and Markdown linting hygiene:**
   - Format bash scripts cleanly (`set -euo pipefail`, 2-space indentation, double-quoted expansions, `shellcheck`-clean).
   - Keep `cspell` fixes scoped to the specific Markdown file with `<!-- cspell:ignore <Word> -->` rather than bloating root `.cspell.json` unless a term is genuinely repository-wide.
   - Keep individual sample READMEs AI-CLI agnostic (plain 1-command deploy, smoke test, and cleanup). Put AI-CLI setup instructions only in the central docs portal and `.agents/cloudshell-quickstart.txt`.
7. **Safety and approval boundaries:**
   - Never add auto-executing Cloud Shell hooks or undocumented query parameters (such as `cloudshell_start_gemini_cli=true`).
   - Never push branches, open pull requests, or publish comments to GitHub without explicit human approval.
   - Never commit internal Google paths, personal workstation paths, hardcoded GCP project IDs, API keys, or secrets.
