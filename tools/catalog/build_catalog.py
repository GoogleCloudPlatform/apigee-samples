#!/usr/bin/env python3
# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

"""Catalog builder for GoogleCloudPlatform/apigee-samples.

Validates every sample metadata.yaml and generates:
  - docs/assets/catalog.json (drives the Sample Explorer and MkDocs sample hook)
  - docs/llms.txt and docs/llms-full.txt (silent site-root agent indexes)
  - Track sample-count CTA blocks inside docs/lenses/*.md markers
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path
from typing import Any

try:
  import yaml
except ImportError:
  print("ERROR: PyYAML is required (pip install pyyaml).", file=sys.stderr)
  sys.exit(2)


VALID_STATUS = frozenset({"active", "deprecated"})
VALID_SCOPE = frozenset({"functional-reference", "multi-service", "plugin", "skills"})
VALID_FORMATS = frozenset({
    "aft-yaml",
    "xml-proxy",
    "xml-sharedflow",
    "java-callout",
    "apihub-plugin",
    "agent-skills",
    "cicd-config",
    "cli-script",
    "networking",
})
LENS_META = {
    "security": (
        "Security",
        "Authentication, OAuth 2.0, JWT, mTLS, DLP, threat protection, Model Armor, and Advanced API Security.",
    ),
    "ai-gateway": (
        "AI Gateway & Agents",
        "LLM proxy mode, prompt and token quotas, semantic caching, multi-provider routing, SSE guardrails, MCP governance, and Vertex AI agents.",
    ),
    "api-hub-discovery": (
        "API Hub & Discovery",
        "API hub cataloging for REST, MCP, and skills, developer portals, and AWS/Azure multi-gateway plugins.",
    ),
    "dev-experience": (
        "Developer Experience",
        "AFT YAML authoring, gcloud CI/CD, Shared Flows vs. AFT, CEL/Java callouts, offline linting, and Apigee Agent Skills.",
    ),
    "performance-operations": (
        "Performance & Operations",
        "Caching, spike arrest, gRPC, WebSockets, OpenTelemetry Cloud Trace, PostClientFlow Cloud Logging, SSE telemetry, shadow mirroring, load balancing, and monitoring.",
    ),
}
VALID_LENSES = frozenset(LENS_META.keys()) | {"getting-started"}

SKIP_TOP_LEVEL = frozenset({
    "docs",
    "images",
    "tools",
    "site",
    "apihub-plugins",
})

GITHUB_BLOB_BASE = "https://github.com/GoogleCloudPlatform/apigee-samples/tree/main"


def discover_sample_dirs(repo_root: Path) -> list[Path]:
  """Return all expected sample directories in deterministic order."""
  dirs: list[Path] = []
  for entry in sorted(repo_root.iterdir()):
    if entry.name.startswith(".") or not entry.is_dir() or entry.name in SKIP_TOP_LEVEL:
      continue
    dirs.append(entry)

  plugins_root = repo_root / "apihub-plugins"
  if plugins_root.is_dir():
    for rel in ("azure-apim", "aws/apigateway", "azure/apim"):
      cand = plugins_root / rel
      if cand.is_dir():
        dirs.append(cand)
  return dirs


def load_and_validate_catalog(repo_root: Path) -> tuple[list[dict[str, Any]], list[str]]:
  """Validate every sample directory's metadata.yaml and return (items, errors)."""
  errors: list[str] = []
  items: list[dict[str, Any]] = []
  seen_ids: set[str] = set()

  for sample_dir in discover_sample_dirs(repo_root):
    rel_dir = sample_dir.relative_to(repo_root).as_posix()
    meta_path = sample_dir / "metadata.yaml"
    readme_path = sample_dir / "README.md"

    if not readme_path.is_file():
      errors.append(f"{rel_dir}: missing README.md")
    if not meta_path.is_file():
      errors.append(f"{rel_dir}: missing metadata.yaml")
      continue

    try:
      data = yaml.safe_load(meta_path.read_text(encoding="utf-8"))
    except Exception as exc:  # pylint: disable=broad-except
      errors.append(f"{rel_dir}/metadata.yaml: YAML parse error: {exc}")
      continue

    if not isinstance(data, dict):
      errors.append(f"{rel_dir}/metadata.yaml: root must be a YAML mapping")
      continue

    for req in ("id", "title", "summary", "status", "scope", "lenses", "platforms", "format"):
      if req not in data or data[req] is None or data[req] == "":
        errors.append(f"{rel_dir}/metadata.yaml: missing required field '{req}'")

    sample_id = str(data.get("id", ""))
    if sample_id in seen_ids:
      errors.append(f"{rel_dir}/metadata.yaml: duplicate id '{sample_id}'")
    elif sample_id:
      seen_ids.add(sample_id)

    status = str(data.get("status", ""))
    if status and status not in VALID_STATUS:
      errors.append(f"{rel_dir}/metadata.yaml: invalid status '{status}'")

    scope = str(data.get("scope", ""))
    if scope and scope not in VALID_SCOPE:
      errors.append(f"{rel_dir}/metadata.yaml: invalid scope '{scope}'")

    fmt = str(data.get("format", ""))
    if fmt and fmt not in VALID_FORMATS:
      errors.append(f"{rel_dir}/metadata.yaml: invalid format '{fmt}'")

    lenses = data.get("lenses") or []
    if not isinstance(lenses, list) or not lenses:
      errors.append(f"{rel_dir}/metadata.yaml: 'lenses' must be a non-empty list")
    else:
      for lens in lenses:
        if lens not in VALID_LENSES:
          errors.append(f"{rel_dir}/metadata.yaml: invalid lens '{lens}'")

    platforms = data.get("platforms")
    if not isinstance(platforms, dict):
      errors.append(f"{rel_dir}/metadata.yaml: 'platforms' must be a mapping")
      platforms = {}
    else:
      for pk in ("apigee_x", "apigee_hybrid"):
        if not isinstance(platforms.get(pk), bool):
          errors.append(f"{rel_dir}/metadata.yaml: platforms.{pk} must be boolean")
      if not platforms.get("compatibility_note"):
        errors.append(f"{rel_dir}/metadata.yaml: missing platforms.compatibility_note")

    for script_field in ("deploy_script", "cleanup_script", "smoke_test"):
      val = data.get(script_field)
      if val:
        script_path = sample_dir / str(val)
        if not script_path.is_file():
          errors.append(f"{rel_dir}/metadata.yaml: {script_field} '{val}' does not exist")

    tutorial_path = None
    default_tut = sample_dir / "docs" / "cloudshell-tutorial.md"
    if default_tut.is_file():
      tutorial_path = default_tut.relative_to(repo_root).as_posix()
    else:
      alt_tuts = sorted((sample_dir / "docs").glob("cloudshell-tutorial*.md")) if (sample_dir / "docs").is_dir() else []
      if alt_tuts:
        tutorial_path = alt_tuts[0].relative_to(repo_root).as_posix()

    item = {
        "id": sample_id,
        "path": rel_dir,
        "title": str(data.get("title", "")),
        "summary": str(data.get("summary", "")),
        "status": status,
        "superseded_by": data.get("superseded_by") or None,
        "scope": scope,
        "lenses": list(lenses) if isinstance(lenses, list) else [],
        "platforms": {
            "apigee_x": bool(platforms.get("apigee_x", True)),
            "apigee_hybrid": bool(platforms.get("apigee_hybrid", True)),
            "min_hybrid_version": platforms.get("min_hybrid_version") or None,
            "compatibility_note": str(platforms.get("compatibility_note", "")),
        },
        "format": fmt,
        "submodules": list(data.get("submodules") or []),
        "policies": list(data.get("policies") or []),
        "deploy_script": data.get("deploy_script") or None,
        "cleanup_script": data.get("cleanup_script") or None,
        "smoke_test": data.get("smoke_test") or None,
        "video_url": data.get("video_url") or None,
        "cloudshell_tutorial": tutorial_path,
        "portal_url": f"samples/{sample_id}/",
        "github_url": f"{GITHUB_BLOB_BASE}/{rel_dir}",
    }
    items.append(item)

  for item in items:
    sup = item.get("superseded_by")
    if sup and sup not in seen_ids:
      errors.append(f"{item['path']}/metadata.yaml: superseded_by '{sup}' not found in catalog")

  items.sort(key=lambda x: (0 if x["status"] == "active" else 1, x["id"]))
  return items, errors


def _format_platform_badge(item: dict[str, Any]) -> str:
  p = item["platforms"]
  if p["apigee_x"] and p["apigee_hybrid"]:
    min_ver = p.get("min_hybrid_version")
    return f"Apigee X & Hybrid {min_ver}+" if min_ver else "Apigee X & Hybrid"
  if p["apigee_x"]:
    return "Apigee X only"
  if p["apigee_hybrid"]:
    min_ver = p.get("min_hybrid_version")
    return f"Apigee Hybrid {min_ver}+ only" if min_ver else "Apigee Hybrid only"
  return "Platform-agnostic"


def render_llms_txt(items: list[dict[str, Any]]) -> str:
  active = [i for i in items if i["status"] == "active"]
  deprecated = [i for i in items if i["status"] == "deprecated"]

  lines = [
      "# GoogleCloudPlatform/apigee-samples",
      "",
      "> Self-contained, live-verified Apigee X and Apigee Hybrid configuration samples and portable Apigee Agent Skills.",
      "",
      "## Guidance",
      "",
      "- Start from active samples below and check each sample's compatibility note for Apigee X vs. Apigee Hybrid support.",
      "- Use Shared Flows + Flow Hooks for organization-wide enforcement and AFT YAML templates/features (with FlowCallout where needed) for proxy-local modularity.",
      "- Full catalog details: [llms-full.txt](llms-full.txt) and [catalog.json](assets/catalog.json).",
      "",
      "## Practitioner Guides",
      "",
  ]
  for lens_id, (lens_title, lens_desc) in LENS_META.items():
    lines.append(f"- [{lens_title}](lenses/{lens_id}.md): {lens_desc}")
  lines.extend([
      "",
      f"## Active Samples ({len(active)})",
      "",
  ])
  for i in active:
    plat = _format_platform_badge(i)
    lines.append(
        f"- [{i['id']}]({i['github_url']}) ({i['format']}, {plat}, {i['scope']}): {i['summary']}"
    )
  if deprecated:
    lines.extend([
        "",
        f"## Superseded Samples ({len(deprecated)})",
        "",
    ])
    for i in deprecated:
      rep = f" -> use {i['superseded_by']}" if i.get("superseded_by") else ""
      lines.append(f"- {i['id']}{rep}: {i['summary']}")
  lines.append("")
  return "\n".join(lines)


def render_llms_full_txt(items: list[dict[str, Any]]) -> str:
  active = [i for i in items if i["status"] == "active"]
  lines = [
      "# GoogleCloudPlatform/apigee-samples - Full Active Reference Index",
      "",
      f"Total active samples: {len(active)}",
      "",
  ]
  for i in active:
    pols = ", ".join(i["policies"]) if i["policies"] else "n/a"
    lenses = ", ".join(i["lenses"])
    lines.extend([
        f"## {i['id']} ({i['title']})",
        f"- Path: `{i['path']}`",
        f"- GitHub: {i['github_url']}",
        f"- Lenses: {lenses}",
        f"- Format: {i['format']} | Scope: {i['scope']}",
        f"- Platform: {_format_platform_badge(i)} ({i['platforms']['compatibility_note']})",
        f"- Summary: {i['summary']}",
        f"- Policies: {pols}",
        f"- Deploy script: `{i['deploy_script'] or 'See README.md'}`",
        f"- Smoke test: `{i['smoke_test'] or 'none'}`",
        f"- Cleanup script: `{i['cleanup_script'] or 'See README.md'}`",
        "",
    ])
  return "\n".join(lines)


def render_lens_markdown_table(lens_id: str, items: list[dict[str, Any]]) -> str:
  active = [i for i in items if i["status"] == "active" and lens_id in i["lenses"]]
  if not active:
    return "_No active samples currently tagged for this lens._"

  lines = [
      "| Sample | Format | Platform | Summary |",
      "| --- | --- | --- | --- |",
  ]
  for i in active:
    plat = _format_platform_badge(i)
    summary = i["summary"].replace("|", "\\|")
    lines.append(
        f"| [`{i['id']}`](../samples/{i['id']}.md) | `{i['format']}` | {plat} | {summary} |"
    )
  return "\n".join(lines)


def render_lens_cta(lens_id: str, items: list[dict[str, Any]]) -> str:
  active = [i for i in items if i["status"] == "active" and lens_id in i["lenses"]]
  title = LENS_META.get(lens_id, (lens_id, ""))[0]
  count = len(active)
  label = "sample" if count == 1 else "samples"
  return (
      '<div class="apigee-track-cta">\n'
      f"  <div>\n"
      f"    <strong>Explore all {count} {title} {label}</strong>\n"
      f"    <p>Filter by policy name, authoring format, or platform compatibility in the Sample Explorer.</p>\n"
      f"  </div>\n"
      f'  <a class="apigee-btn-primary" href="../../samples/?track={lens_id}">Open {title} in Sample Explorer</a>\n'
      "</div>"
  )


def _write_or_check(path: Path, content: str, check_only: bool, stale: list[str], repo_root: Path) -> None:
  rel = path.relative_to(repo_root).as_posix()
  existing = path.read_text(encoding="utf-8") if path.is_file() else None
  if existing != content:
    if check_only:
      stale.append(rel)
    else:
      path.parent.mkdir(parents=True, exist_ok=True)
      path.write_text(content, encoding="utf-8")


def sync_lens_markdown_pages(
    repo_root: Path, items: list[dict[str, Any]], check_only: bool, stale: list[str]
) -> None:
  lenses_dir = repo_root / "docs" / "lenses"
  if not lenses_dir.is_dir():
    return
  table_pattern = re.compile(
      r"(<!-- BEGIN GENERATED CATALOG: ([a-z0-9-]+) -->\n).*?(<!-- END GENERATED CATALOG: \2 -->)",
      re.DOTALL,
  )
  cta_pattern = re.compile(
      r"(<!-- BEGIN TRACK CTA: ([a-z0-9-]+) -->\n).*?(<!-- END TRACK CTA: \2 -->)",
      re.DOTALL,
  )
  for md_file in sorted(lenses_dir.glob("*.md")):
    orig = md_file.read_text(encoding="utf-8")

    def _repl_table(match: re.Match[str]) -> str:
      lens_id = match.group(2)
      table = render_lens_markdown_table(lens_id, items)
      return f"{match.group(1)}{table}\n{match.group(3)}"

    def _repl_cta(match: re.Match[str]) -> str:
      lens_id = match.group(2)
      cta = render_lens_cta(lens_id, items)
      return f"{match.group(1)}{cta}\n{match.group(3)}"

    updated = table_pattern.sub(_repl_table, orig)
    updated = cta_pattern.sub(_repl_cta, updated)
    if updated != orig:
      rel = md_file.relative_to(repo_root).as_posix()
      if check_only:
        stale.append(rel)
      else:
        md_file.write_text(updated, encoding="utf-8")


def build(repo_root: Path, check_only: bool = False) -> int:
  items, errors = load_and_validate_catalog(repo_root)
  if errors:
    for err in errors:
      print(f"[ERROR] {err}", file=sys.stderr)
    print(f"Catalog validation failed with {len(errors)} error(s).", file=sys.stderr)
    return 1

  stale: list[str] = []
  docs_dir = repo_root / "docs"

  catalog_payload = {
      "version": 1,
      "total_samples": len(items),
      "active_samples": sum(1 for i in items if i["status"] == "active"),
      "deprecated_samples": sum(1 for i in items if i["status"] == "deprecated"),
      "lenses": {k: {"title": v[0], "description": v[1]} for k, v in LENS_META.items()},
      "samples": items,
  }
  _write_or_check(
      docs_dir / "assets" / "catalog.json",
      json.dumps(catalog_payload, indent=2) + "\n",
      check_only,
      stale,
      repo_root,
  )
  _write_or_check(docs_dir / "llms.txt", render_llms_txt(items), check_only, stale, repo_root)
  _write_or_check(docs_dir / "llms-full.txt", render_llms_full_txt(items), check_only, stale, repo_root)
  sync_lens_markdown_pages(repo_root, items, check_only, stale)

  if check_only and stale:
    print("Catalog artifacts are out of date. Run: python3 tools/catalog/build_catalog.py", file=sys.stderr)
    for rel in stale:
      print(f"  stale: {rel}", file=sys.stderr)
    return 1

  action = "Validated" if check_only else "Generated"
  print(
      f"{action} catalog for {len(items)} sample(s) "
      f"({catalog_payload['active_samples']} active, {catalog_payload['deprecated_samples']} deprecated)."
  )
  return 0


def main(argv: list[str] | None = None) -> int:
  parser = argparse.ArgumentParser(description="Build and validate the apigee-samples metadata catalog.")
  parser.add_argument("--repo-root", default=".", help="Path to repository root (default: .)")
  parser.add_argument(
      "--check",
      action="store_true",
      help="Validate metadata.yaml and fail if generated docs/ catalog files are stale.",
  )
  args = parser.parse_args(argv)
  return build(Path(args.repo_root).resolve(), check_only=args.check)


if __name__ == "__main__":
  sys.exit(main())
