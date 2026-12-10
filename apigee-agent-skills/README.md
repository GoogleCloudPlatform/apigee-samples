<!-- cspell:ignore agy aftlint apihub frontmatter guardrails -->
# Apigee Agent Skills (`agentskills.io`)

Self-contained collection of 7 production-hardened, progressive-disclosure Apigee proxy skills following the open [Agent Skills](https://agentskills.io) format. Install them into Antigravity CLI (`agy`), Gemini CLI (`gemini`), Claude Code, Cursor, or Codex to bring Apigee security, performance, AFT YAML, AI Gateway, API hub, and zero-Node review guidance into any customer repository.

**Compatibility:** Works with Apigee X and Apigee Hybrid proxy authoring. Non-proxy Apigee Hybrid cluster and Helm operations live outside `apigee-samples` in dedicated platform skills repositories (`GoogleCloudPlatform/apigee-skills` and `google/skills`).

## Included Skills (7)

| Skill | Purpose |
| --- | --- |
| [`apigee-aft-authoring`](skills/apigee-aft-authoring/SKILL.md) | Authoring Apigee Feature Templates (`template.yaml` + `features/*.yaml`), avoiding `gcloud` compiler traps, and applying the Shared Flows vs. AFT boundary |
| [`apigee-deploy-and-ops`](skills/apigee-deploy-and-ops/SKILL.md) | Auth (ADC fallback), `gcloud apigee` import/deploy, `apigeecli` CRUD (Products, Developers, Apps, KVMs, TargetServers, Shared Flows), and Console Debug links |
| [`apigee-security-engineering`](skills/apigee-security-engineering/SKILL.md) | Zero-trust proxy hardening: Content-Type bypasses, JSON duplicate-key differentials, HPP, JWT/OAuth2/mTLS, MessageTemplate injection/SSRF, FaultRules, Rhino JS, and Java `BaseCallout` |
| [`apigee-performance-engineering`](skills/apigee-performance-engineering/SKILL.md) | NIO vs. worker threading, Prometheus cardinality, streaming preservation, 5-rung custom code ladder, MessageTemplate chaining, Rhino JS hygiene, and thread-safe Java callouts |
| [`apigee-ai-gateway`](skills/apigee-ai-gateway/SKILL.md) | Native `LLM` and `MCP` proxy modes, `PromptTokenLimit`, `LLMTokenQuota`, `SanitizeUserPrompt`, `SanitizeModelResponse`, SSE `EventFlow`, and semantic caching |
| [`apigee-proxy-review`](skills/apigee-proxy-review/SKILL.md) | Zero-Node skill-based `apigeelint` replacement combining bundled deterministic `scripts/aft_lint.py` with semantic security and performance auditing |
| [`apigee-apihub-integration`](skills/apigee-apihub-integration/SKILL.md) | `gcloud apihub`, API hub Remote MCP Server (`apihub.googleapis.com/mcp`), `ConfigureAndDeployServer`, Spectral linting, and portal publishing |

## Install Into Your Workspace

Copy all 7 skills (or pick only the ones you need) into your project's `.agents/skills/` directory (discovered automatically by Antigravity CLI, Gemini CLI, Claude Code, Cursor, and Codex):

```bash
mkdir -p /path/to/your-repo/.agents/skills
cp -R skills/* /path/to/your-repo/.agents/skills/
```

Or install directly with Gemini CLI:

```bash
gemini skills install --path ./skills/apigee-proxy-review
```

## Run the Bundled Zero-Node Linter Directly

Inside your own repository (passing `--skip-ex001` if you do not use `/v1/samples/` basePaths):

```bash
python3 skills/apigee-proxy-review/scripts/aft_lint.py --skip-ex001 --strict /path/to/your-proxy
```

## Validate This Skill Pack

Run the included validation script to verify `agentskills.io` frontmatter, progressive-disclosure link integrity, public sanitization, and planted-bug detection:

```bash
./validate-skills.sh
```
