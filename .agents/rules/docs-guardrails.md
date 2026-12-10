<!-- cspell:ignore aftlint apihub frontmatter guardrails infra llms mkdocs shlib -->
# Documentation Guardrails

These rules apply to the root `README.md`, all `docs/` portal pages, every sample `README.md`, `metadata.yaml`, and every `docs/cloudshell-tutorial*.md` walkthrough in `GoogleCloudPlatform/apigee-samples`. They are verified automatically by `python3 tools/catalog/check_docs_quality.py`.

1. **Customer-first, constructive Google Cloud voice:**
   - Write directly to practitioners solving real Apigee problems.
   - Never disparage Apigee tools or formats (for example, calling AFT, `gcloud`, or XML "brittle" or referring to "compiler traps"). Frame guidance constructively ("use Shared Flows + Flow Hooks for org-wide enforcement; use AFT YAML for proxy-local authoring").
   - Never leak internal maintainer jargon into public docs or `metadata.yaml` (avoid terms such as `Zero-Node`, `Layer A`, `Layer B`, `Machine-Readable Index`, `live-verified`, or `functional references`; use plain phrases like `working samples`).
   - Do not use emojis, em-dashes, or en-dashes in public documentation.
   - Lead portal overview copy with customer outcomes and capabilities rather than internal test mechanics. Call sample verification scripts `tests` rather than repeating "smoke test" across public prose.
   - Refer to the product simply as `Apigee` (never `Google Cloud Apigee`).
   - Keep platform compatibility notes scoped to each sample (`README.md` + `metadata.yaml`) and the Sample Explorer platform filter rather than repeating Apigee X vs. Hybrid disclaimers across the homepage or track intros.
   - Write AI quickstart prompts in natural practitioner language (expressing desired capabilities such as OAuth 2.0 client credentials or per-tool MCP quotas) rather than requiring users to cite specific sample folder slugs or skill file paths.
   - Avoid casual filler (`Let's get started!`, `Congrats`, `Congratulations!`, `Yay!`). Use direct headings such as `## Quickstart with Cloud Shell`, `## Summary`, and `## Cleanup`.

2. **Single source of truth for sample documentation:**
   - `<sample>/README.md` is the only tracked documentation source for each sample.
   - At MkDocs build time, `tools/catalog/mkdocs_samples_hook.py` renders every `<sample>/README.md` into `/samples/<id>/`, rewrites relative file links to GitHub source, keeps sibling sample links inside the portal, and copies local diagrams into the site build.
   - Never commit duplicate sample markdown pages under `docs/samples/` (only `docs/samples/index.md` belongs in Git).

3. **Portal information architecture (Decide vs. Find):**
   - Keep top navigation to 4 balanced tabs: `Overview`, `Samples`, `Guides` (including `Ecosystem & Tooling`), and `AI Quickstart`.
   - **Guides (`docs/lenses/*.md`)** focus on decision matrices, trade-offs, and best practices, linking directly to in-portal sample pages (`../samples/<id>.md`) and pre-filtered Sample Explorer views (`../../samples/?track=<lens>`). Do not duplicate full static catalog tables in Guide pages.
   - **Sample Explorer (`docs/samples/index.md`)** handles faceted filtering across all samples and opens cards inside the portal (`/samples/<id>/`), keeping `Open in Cloud Shell` and `View source on GitHub` in the rendered sample page header right beside prerequisites.
   - Serve `docs/llms.txt` and `docs/llms-full.txt` silently at the site root (referenced only in `AGENTS.md`, never as visible "Machine-Readable Index" sections on human pages).

4. **No complexity or difficulty badges:**
   - Do not tag or badge samples as `Advanced solution`, `advanced-solution`, or "complex".
   - Use `scope: multi-service` in `metadata.yaml` when a sample provisions external Google Cloud infrastructure (such as Global Load Balancer, Private CA, or GKE), and describe the exact prerequisite factually in `platforms.compatibility_note`.

5. **Preserve YouTube walkthrough links:**
   - Whenever a sample has an existing YouTube walkthrough link in `README.md`, preserve it during migrations or rewrites and record it in `metadata.yaml` under `video_url`.
   - Always use descriptive alt text on YouTube thumbnail links (never placeholder `Alt text`).

6. **Cloud Shell tutorial hygiene:**
   - Spell `Cloud Shell` consistently (never `CloudShell` or `Cloud shell`).
   - Use `## Quickstart with Cloud Shell` for the README quickstart heading.
   - Keep `<walkthrough-editor-open-file filePath="...">` targets and `cloudshell_tutorial=...` URLs pointing to real files in the repository, and keep tutorial commands aligned with the sample's current scripts (zero stale `shlib/` or retired test commands).
