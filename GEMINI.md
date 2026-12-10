<!-- cspell:ignore aftlint guardrails llms -->
# Gemini CLI Instructions for `GoogleCloudPlatform/apigee-samples`

@AGENTS.md

## Mode routing quick reference

- **Building, auditing, or migrating a customer's own proxy (AI Quickstart):** Load portable skills from `apigee-agent-skills/skills/*/SKILL.md`, browse reference samples via `docs/llms.txt` and `docs/assets/catalog.json`, and validate with `python3 tools/aft-lint/aft_lint.py --skip-ex001 --include-xml --strict <dir>`.
- **Maintaining or contributing samples inside `apigee-samples`:** Load all four always-on rule files:
  - `.agents/rules/repo-guardrails.md`
  - `.agents/rules/apigee-proxy-guardrails.md`
  - `.agents/rules/verification-guardrails.md`
  - `.agents/rules/docs-guardrails.md`
- **Running an existing sample in Cloud Shell:** Load `.agents/skills/apigee-sample-runner/SKILL.md`.
