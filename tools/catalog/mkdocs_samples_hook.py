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

"""MkDocs build hook that renders every sample README.md into /samples/<id>/.

Keeps each <sample>/README.md as the single source of truth in Git while
rendering rich in-portal documentation pages with metadata headers, Cloud Shell
launch links, preserved YouTube links, rewritten source links, and inline local
architecture diagrams.
"""

from __future__ import annotations

import html
import json
import re
import urllib.parse
from pathlib import Path
from typing import Any

try:
  from mkdocs.structure.files import File
except ImportError:  # pragma: no cover - allows standalone unit tests without mkdocs
  File = None  # type: ignore[assignment]

GITHUB_REPO = "https://github.com/GoogleCloudPlatform/apigee-samples"
GITHUB_BLOB_BASE = f"{GITHUB_REPO}/blob/main"
GITHUB_TREE_BASE = f"{GITHUB_REPO}/tree/main"

FORMAT_LABELS = {
    "aft-yaml": "AFT YAML",
    "xml-proxy": "XML Proxy",
    "xml-sharedflow": "XML Shared Flow",
    "java-callout": "Java Callout",
    "apihub-plugin": "API hub Plugin",
    "agent-skills": "Agent Skills",
    "cicd-config": "CI/CD Config",
    "cli-script": "CLI / API Script",
    "networking": "Networking",
}

IMAGE_EXTS = frozenset({".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp"})

# Matches nested linked images [![alt](img)](href) and standard Markdown links/images.
NESTED_IMG_LINK_RE = re.compile(r"(\[!\[[^\]]*\]\()([^)\s]+)(\)\]\()([^)\s]+)(\))")
MD_LINK_RE = re.compile(r"(!?\[[^\]]*\]\()([^)\s]+)([^)]*\))")
REF_LINK_RE = re.compile(r"(?m)^(\[[^\]]+\]:\s*)(\S+)(.*)$")
HTML_IMG_RE = re.compile(r"<img\b([^>]*?)/?>", re.IGNORECASE)
ATTR_RE = re.compile(r'([a-zA-Z0-9_-]+)\s*=\s*(?:"([^"]*)"|\'([^\']*)\')')

# Matches standalone "Open in Cloud Shell" section with only the button + brief intro.
CLOUDSHELL_SECTION_RE = re.compile(
    r"(?ms)^##\s+(?:\(QuickStart\)\s+Setup using Cloud\s*Shell|Quickstart with Cloud Shell)\s*\n+"
    r"(?:(?:Use the following|Launch the interactive)[^\n]*\n+)?"
    r"\[!\[Open in Cloud Shell\]\([^)]+\)\]\([^)]+\)\s*\n*"
)
CLOUDSHELL_BADGE_LINE_RE = re.compile(
    r"(?m)^\[!\[Open in Cloud Shell\]\([^)]+\)\]\([^)]+\)\s*\n?"
)

_CATALOG_CACHE: dict[str, Any] | None = None


def _repo_root(config: Any) -> Path:
  return Path(config["config_file_path"]).resolve().parent


def _load_catalog(config: Any, force_reload: bool = False) -> dict[str, Any]:
  global _CATALOG_CACHE  # pylint: disable=global-statement
  if _CATALOG_CACHE is None or force_reload:
    catalog_path = _repo_root(config) / "docs" / "assets" / "catalog.json"
    _CATALOG_CACHE = json.loads(catalog_path.read_text(encoding="utf-8"))
  return _CATALOG_CACHE


def _platform_badge(platforms: dict[str, Any]) -> tuple[str, str]:
  if platforms.get("apigee_x") and platforms.get("apigee_hybrid"):
    return "Apigee X & Hybrid", "apigee-badge is-success"
  if platforms.get("apigee_x"):
    return "Apigee X only", "apigee-badge is-warn"
  if platforms.get("apigee_hybrid"):
    return "Apigee Hybrid only", "apigee-badge"
  return "Platform-agnostic", "apigee-badge"


def _cloudshell_url(sample: dict[str, Any]) -> str:
  tutorial = sample.get("cloudshell_tutorial")
  if tutorial:
    params = {
        "cloudshell_git_repo": GITHUB_REPO,
        "cloudshell_git_branch": "main",
        "cloudshell_workspace": ".",
        "cloudshell_tutorial": tutorial,
    }
  else:
    params = {
        "cloudshell_git_repo": GITHUB_REPO,
        "cloudshell_git_branch": "main",
        "cloudshell_workspace": sample["path"],
        "cloudshell_open_in_editor": "README.md,env.sh",
        "cloudshell_print": ".agents/cloudshell-quickstart.txt",
    }
  return "https://shell.cloud.google.com/cloudshell/open?" + urllib.parse.urlencode(params)


def _render_header_html(sample: dict[str, Any], lenses_meta: dict[str, Any]) -> str:
  fmt = sample["format"]
  fmt_label = html.escape(FORMAT_LABELS.get(fmt, fmt))
  fmt_cls = "apigee-badge is-primary" if fmt == "aft-yaml" else "apigee-badge"
  plat_label, plat_cls = _platform_badge(sample["platforms"])

  badges = [
      f'<span class="{fmt_cls}">{fmt_label}</span>',
      f'<span class="{plat_cls}">{html.escape(plat_label)}</span>',
  ]
  for lens_id in sample.get("lenses") or []:
    if lens_id in lenses_meta:
      lens_title = html.escape(lenses_meta[lens_id]["title"])
      badges.append(
          f'<a class="apigee-track-pill" href="../?track={urllib.parse.quote(lens_id)}">{lens_title}</a>'
      )

  policy_html = ""
  policies = sample.get("policies") or []
  if policies:
    chips = "".join(
        f'<span class="apigee-policy-chip">{html.escape(p)}</span>' for p in policies
    )
    policy_html = f'  <div class="apigee-policy-row">{chips}</div>\n'

  note = html.escape(sample["platforms"].get("compatibility_note", ""))
  cs_url = html.escape(_cloudshell_url(sample), quote=True)
  gh_url = html.escape(sample["github_url"], quote=True)

  actions = [
      f'<a class="apigee-btn-primary" href="{cs_url}" target="_blank" rel="noopener noreferrer">Open in Cloud Shell</a>',
      f'<a class="apigee-btn-secondary" href="{gh_url}" target="_blank" rel="noopener noreferrer">View source on GitHub</a>',
  ]
  if sample.get("video_url"):
    vid_url = html.escape(sample["video_url"], quote=True)
    actions.append(
        f'<a class="apigee-btn-secondary" href="{vid_url}" target="_blank" rel="noopener noreferrer">Watch video</a>'
    )
  actions.append('<a class="apigee-btn-secondary" href="../">All samples</a>')

  parts = [
      '<div class="apigee-sample-header">',
      f'  <div class="apigee-badge-row">{"".join(badges)}</div>',
      f'  <p class="apigee-sample-header-note">{note}</p>',
  ]
  if policy_html:
    parts.append(policy_html.rstrip("\n"))
  parts.append(f'  <div class="apigee-sample-header-actions">{"".join(actions)}</div>')
  parts.append("</div>")

  if sample.get("status") == "deprecated":
    sup = sample.get("superseded_by")
    if sup:
      parts.extend([
          "",
          '!!! warning "Superseded sample"',
          f"    This sample has been superseded by [`{sup}`]({sup}.md). Use the newer sample for current projects.",
      ])
    else:
      parts.extend([
          "",
          '!!! warning "Superseded sample"',
          "    This sample is kept for historical reference only.",
      ])

  return "\n".join(parts)


def _strip_leading_comments(text: str) -> str:
  # Strip leading HTML comments (Apache 2.0 headers, cspell directives) cleanly.
  stripped = text.lstrip("\ufeff")
  while True:
    m = re.match(r"^\s*<!--.*?-->\s*", stripped, flags=re.DOTALL)
    if not m:
      break
    stripped = stripped[m.end():]
  return stripped


def _extract_h1_and_body(text: str, fallback_title: str) -> tuple[str, str]:
  lines = text.splitlines()
  for idx, line in enumerate(lines):
    if line.strip() == "":
      continue
    if line.startswith("# "):
      heading = line[2:].strip()
      body = "\n".join(lines[idx + 1:]).lstrip("\n")
      return heading, body
    break
  return fallback_title, text


def _rewrite_non_code_segments(
    body: str,
    sample: dict[str, Any],
    repo_root: Path,
    path_to_sample_id: dict[Path, str],
    collected_assets: dict[str, Path],
) -> str:
  sample_dir = (repo_root / sample["path"]).resolve()
  sample_id = sample["id"]

  def _register_asset(resolved_file: Path) -> str:
    rel_to_repo = resolved_file.relative_to(repo_root).as_posix()
    asset_uri = f"samples/_assets/{sample_id}/{rel_to_repo}"
    collected_assets[asset_uri] = resolved_file
    return f"_assets/{sample_id}/{rel_to_repo}"

  def _rewrite_href(href: str, is_image: bool) -> str:
    if href.startswith(("http://", "https://", "mailto:", "#", "<", "data:")):
      return href

    frag = ""
    base_href = href
    if "#" in base_href:
      base_href, frag = base_href.split("#", 1)
      frag = "#" + frag
    if not base_href:
      return href

    resolved = (sample_dir / base_href).resolve()
    try:
      rel_from_repo = resolved.relative_to(repo_root)
    except ValueError:
      return href

    if is_image or (resolved.is_file() and resolved.suffix.lower() in IMAGE_EXTS):
      if resolved.is_file():
        return _register_asset(resolved)
      return href

    # Sibling sample directory or its README.md -> keep inside portal!
    if resolved in path_to_sample_id:
      return f"{path_to_sample_id[resolved]}.md{frag}"
    if resolved.name == "README.md" and resolved.parent in path_to_sample_id:
      return f"{path_to_sample_id[resolved.parent]}.md{frag}"

    # Other repository files/directories -> link directly to GitHub source.
    rel_posix = rel_from_repo.as_posix()
    if resolved.is_dir():
      return f"{GITHUB_TREE_BASE}/{rel_posix}{frag}"
    if resolved.is_file():
      return f"{GITHUB_BLOB_BASE}/{rel_posix}{frag}"
    return href

  def _transform_chunk(chunk: str) -> str:
    # Convert local relative HTML <img src="..."> to Markdown image syntax so MkDocs
    # resolves relative directory URLs cleanly under --strict.
    def _repl_img_tag(match: re.Match[str]) -> str:
      attrs_raw = match.group(1)
      attrs = {m.group(1).lower(): (m.group(2) if m.group(2) is not None else m.group(3)) for m in ATTR_RE.finditer(attrs_raw)}
      src = attrs.get("src", "")
      if not src or src.startswith(("http://", "https://", "data:")):
        return match.group(0)
      new_src = _rewrite_href(src, is_image=True)
      alt = attrs.get("alt") or "Architecture diagram"
      return f"![{alt}]({new_src})"

    chunk = HTML_IMG_RE.sub(_repl_img_tag, chunk)

    def _repl_nested_img_link(match: re.Match[str]) -> str:
      p1, img_href, p2, link_href, p3 = match.groups()
      new_img = _rewrite_href(img_href, is_image=True)
      new_link = _rewrite_href(link_href, is_image=False)
      return f"{p1}{new_img}{p2}{new_link}{p3}"

    chunk = NESTED_IMG_LINK_RE.sub(_repl_nested_img_link, chunk)

    def _repl_md_link(match: re.Match[str]) -> str:
      prefix, href, suffix = match.group(1), match.group(2), match.group(3)
      is_img = prefix.startswith("!")
      new_href = _rewrite_href(href, is_image=is_img)
      return f"{prefix}{new_href}{suffix}"

    chunk = MD_LINK_RE.sub(_repl_md_link, chunk)

    def _repl_ref_link(match: re.Match[str]) -> str:
      prefix, href, suffix = match.group(1), match.group(2), match.group(3)
      new_href = _rewrite_href(href, is_image=False)
      return f"{prefix}{new_href}{suffix}"

    return REF_LINK_RE.sub(_repl_ref_link, chunk)

  # Split around fenced code blocks so code examples are never modified.
  out_parts: list[str] = []
  in_fence = False
  fence_marker = ""
  buf: list[str] = []

  for line in body.splitlines(keepends=True):
    stripped = line.lstrip()
    if not in_fence:
      m_open = re.match(r"^(`{3,}|~{3,})", stripped)
      if m_open:
        if buf:
          out_parts.append(_transform_chunk("".join(buf)))
          buf = []
        in_fence = True
        fence_marker = m_open.group(1)[0] * len(m_open.group(1))
        out_parts.append(line)
      else:
        buf.append(line)
    else:
      out_parts.append(line)
      if stripped.startswith(fence_marker) and stripped.strip() == fence_marker:
        in_fence = False
        fence_marker = ""

  if buf:
    out_parts.append(_transform_chunk("".join(buf)))

  return "".join(out_parts)


def render_sample_page(
    sample: dict[str, Any],
    lenses_meta: dict[str, Any],
    repo_root: Path,
    path_to_sample_id: dict[Path, str],
    collected_assets: dict[str, Path],
) -> str:
  readme_path = repo_root / sample["path"] / "README.md"
  raw = readme_path.read_text(encoding="utf-8")
  cleaned = _strip_leading_comments(raw)
  heading, body = _extract_h1_and_body(cleaned, sample["title"])

  # Strip duplicate raw Open in Cloud Shell badge (replaced by the header action button).
  body = CLOUDSHELL_SECTION_RE.sub("", body)
  body = CLOUDSHELL_BADGE_LINE_RE.sub("", body)

  body = _rewrite_non_code_segments(
      body, sample, repo_root, path_to_sample_id, collected_assets
  )

  header_html = _render_header_html(sample, lenses_meta)
  yaml_title = json.dumps(sample["title"])
  return (
      f"---\n"
      f"title: {yaml_title}\n"
      f"---\n\n"
      f"# {heading}\n\n"
      f"{header_html}\n\n"
      f"{body.lstrip()}"
  )


def on_config(config: Any) -> Any:
  catalog = _load_catalog(config, force_reload=True)
  samples = catalog.get("samples") or []
  active = [s for s in samples if s.get("status") == "active"]
  deprecated = [s for s in samples if s.get("status") == "deprecated"]

  samples_nav: list[Any] = [
      "samples/index.md",
      {"Active Samples": [{s["title"]: f"samples/{s['id']}.md"} for s in active]},
  ]
  if deprecated:
    samples_nav.append(
        {"Superseded Samples": [{s["title"]: f"samples/{s['id']}.md"} for s in deprecated]}
    )

  for entry in config.get("nav") or []:
    if isinstance(entry, dict) and "Samples" in entry:
      entry["Samples"] = samples_nav
      break
  return config


def on_files(files: Any, config: Any) -> Any:
  repo_root = _repo_root(config)
  catalog = _load_catalog(config)
  lenses_meta = catalog.get("lenses") or {}
  samples = catalog.get("samples") or []

  path_to_sample_id = {
      (repo_root / s["path"]).resolve(): s["id"] for s in samples
  }
  collected_assets: dict[str, Path] = {}

  for sample in samples:
    md_content = render_sample_page(
        sample, lenses_meta, repo_root, path_to_sample_id, collected_assets
    )
    files.append(
        File.generated(
            config,
            src_uri=f"samples/{sample['id']}.md",
            content=md_content,
        )
    )

  for asset_uri, abs_path in sorted(collected_assets.items()):
    files.append(
        File.generated(
            config,
            src_uri=asset_uri,
            content=abs_path.read_bytes(),
        )
    )

  return files


def on_page_markdown(markdown: str, page: Any, config: Any, files: Any) -> str:
  del files
  src = page.file.src_uri
  if src.startswith("samples/") and src != "samples/index.md" and src.endswith(".md"):
    sample_id = src[len("samples/") : -len(".md")]
    catalog = _load_catalog(config)
    for sample in catalog.get("samples") or []:
      if sample["id"] == sample_id:
        page.edit_url = f"{GITHUB_REPO}/edit/main/{sample['path']}/README.md"
        break
  return markdown
