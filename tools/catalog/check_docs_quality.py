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

"""Deterministic documentation quality verifier for apigee-samples.

Enforces the standards documented in .agents/rules/docs-guardrails.md:
  - Customer-first tone (no emojis, em/en dashes, internal jargon, or disparaging copy)
  - Single source of truth (no committed duplicate sample markdown under docs/samples/)
  - No complexity badges or advanced-solution scope labels
  - Preserved YouTube walkthrough links synced to metadata.yaml with descriptive alt text
  - Consistent Cloud Shell naming, headings, tutorial filePath links, and clean closing
  - Guide vs. Sample Explorer separation (no visible llms*.txt links on portal pages)
  - Clean build-time sample rendering via mkdocs_samples_hook (zero broken links/anchors)
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from typing import Any

import build_catalog
import mkdocs_samples_hook

EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF]")
YOUTUBE_RE = re.compile(
    r"https?://(?:www\.)?(?:youtube\.com/watch\?v=[^\s\)\"'>]+|youtu\.be/[^\s\)\"'>]+)"
)
BANNED_PUBLIC_PHRASES = (
    (re.compile(r"(?i)\bzero-node\b"), "internal jargon 'zero-Node'"),
    (re.compile(r"(?i)\blayer\s+[ab]\b"), "internal jargon 'Layer A/B'"),
    (re.compile(r"(?i)machine-readable\s+index"), "visible 'Machine-Readable Index' section"),
    (re.compile(r"(?i)\bbrittle\b"), "disparaging phrasing ('brittle')"),
    (re.compile(r"(?i)compiler\s+traps?"), "disparaging phrasing ('compiler traps')"),
    (re.compile(r"(?i)\badvanced[\s-]solution\b"), "complexity label ('advanced solution')"),
    (re.compile(r"(?i)\bsmoke[\s-]tests?\b"), "repetitive 'smoke test' phrasing (use 'test' or 'tests')"),
    (re.compile(r"(?i)\bgoogle\s+cloud\s+apigee\b"), "product naming ('Google Cloud Apigee' -> use 'Apigee')"),
    (re.compile(r"(?i)\blive-verified\b"), "internal jargon ('live-verified')"),
    (re.compile(r"(?i)\bfunctional\s+references?\b"), "internal jargon ('functional reference(s)' -> use 'working samples')"),
)
NESTED_IMG_LINK_RE = re.compile(r"\[!\[[^\]]*\]\(([^)\s]+)\)\]\(([^)\s]+)\)")
MD_LINK_RE = re.compile(r"(!?\[[^\]]*\]\()([^)\s]+)([^)]*\))")
WALKTHROUGH_FILE_RE = re.compile(r'walkthrough-editor-open-file[^>]+filePath="([^"]+)"')
CLOUDSHELL_TUTORIAL_PARAM_RE = re.compile(r"cloudshell_tutorial=([^&\)\"'\s]+)")


def _strip_fenced_code(text: str) -> str:
  out: list[str] = []
  in_fence = False
  fence = ""
  for line in text.splitlines(keepends=True):
    s = line.lstrip()
    if not in_fence:
      m = re.match(r"^(`{3,}|~{3,})", s)
      if m:
        in_fence = True
        fence = m.group(1)[0] * len(m.group(1))
        out.append("\n")
        continue
      out.append(line)
    else:
      out.append("\n")
      if s.startswith(fence) and s.strip() == fence:
        in_fence = False
        fence = ""
  return "".join(out)


def _slugify(text: str) -> str:
  s = re.sub(r"[`*_~\[\]()]", "", text).strip().lower()
  s = re.sub(r"[^\w\s-]", "", s)
  return re.sub(r"[-\s]+", "-", s).strip("-")


def _check_prose_hygiene(
    rel: str, text: str, errors: list[str], *, check_filler: bool = False
) -> None:
  prose = _strip_fenced_code(text)
  prose_no_inline_code = re.sub(r"`[^`]*`", "", prose)
  if "\u2014" in prose or "\u2013" in prose:
    errors.append(f"{rel}: contains em-dash or en-dash outside code blocks")
  if EMOJI_RE.search(prose):
    errors.append(f"{rel}: contains emoji character(s) outside code blocks")
  for pattern, label in BANNED_PUBLIC_PHRASES:
    if pattern.search(prose_no_inline_code):
      errors.append(f"{rel}: contains banned {label}")
  if re.search(r"\bCloudShell\b", re.sub(r"https?://\S+", "", prose)):
    errors.append(f"{rel}: spell 'Cloud Shell' with a space (found 'CloudShell')")
  if check_filler:
    if "(QuickStart)" in prose:
      errors.append(f"{rel}: replace '(QuickStart)' heading with '## Quickstart with Cloud Shell'")
    if re.search(r"(?mi)^\s*let's get started!\s*$", prose):
      errors.append(f"{rel}: remove casual filler 'Let's get started!'")
    if re.search(r"(?i)\bcongrats\b|\bcongratulations!\b|^##\s+congratulations\b", prose, re.MULTILINE):
      errors.append(f"{rel}: replace 'Congrats'/'Congratulations!' with a direct summary")


def check_repo(repo_root: Path) -> list[str]:
  errors: list[str] = []

  items, cat_errors = build_catalog.load_and_validate_catalog(repo_root)
  errors.extend(cat_errors)

  # 1. Single source of truth: no committed duplicate sample markdown under docs/samples/.
  docs_samples = repo_root / "docs" / "samples"
  if docs_samples.is_dir():
    for md in sorted(docs_samples.rglob("*.md")):
      if md.relative_to(docs_samples).as_posix() != "index.md":
        errors.append(
            f"{md.relative_to(repo_root).as_posix()}: duplicate sample page in docs/samples/ "
            "(sample READMEs are rendered at build time by mkdocs_samples_hook.py)"
        )

  # 2. Root README and portal docs/ pages.
  root_readme = repo_root / "README.md"
  if root_readme.is_file():
    _check_prose_hygiene("README.md", root_readme.read_text(encoding="utf-8"), errors)

  docs_dir = repo_root / "docs"
  if docs_dir.is_dir():
    for md in sorted(docs_dir.rglob("*.md")):
      rel = md.relative_to(repo_root).as_posix()
      txt = md.read_text(encoding="utf-8")
      _check_prose_hygiene(rel, txt, errors)
      prose = _strip_fenced_code(txt)
      if re.search(r"llms(?:-[a-z0-9-]+)?\.txt", prose):
        errors.append(f"{rel}: visible reference to llms*.txt on a human portal page")

  # 3. Sample READMEs, metadata.yaml, Cloud Shell tutorials, and rendered hook output.
  path_to_id = {(repo_root / s["path"]).resolve(): s["id"] for s in items}
  lenses_meta = {k: {"title": v[0], "description": v[1]} for k, v in build_catalog.LENS_META.items()}

  for s in items:
    sdir = repo_root / s["path"]
    meta_rel = f"{s['path']}/metadata.yaml"
    meta_blob = f"{s['title']} {s['summary']} {s['platforms']['compatibility_note']}"
    for pattern, label in BANNED_PUBLIC_PHRASES:
      if pattern.search(meta_blob):
        errors.append(f"{meta_rel}: contains banned {label}")

    readme_path = sdir / "README.md"
    readme_rel = f"{s['path']}/README.md"
    if not readme_path.is_file():
      continue
    readme_txt = readme_path.read_text(encoding="utf-8")

    # YouTube link preservation check (applies to both active and deprecated samples).
    yt_urls = sorted(set(YOUTUBE_RE.findall(readme_txt)))
    if yt_urls and not s.get("video_url"):
      errors.append(
          f"{meta_rel}: README.md links to YouTube ({yt_urls[0]}) but metadata.yaml lacks video_url"
      )

    if s["status"] == "active":
      _check_prose_hygiene(readme_rel, readme_txt, errors, check_filler=True)
      if "[![Alt text]" in readme_txt:
        errors.append(f"{readme_rel}: replace placeholder '[![Alt text]' with descriptive alt text")
      if "shlib/" in _strip_fenced_code(readme_txt):
        errors.append(f"{readme_rel}: stale reference to removed shlib/")

      for m in CLOUDSHELL_TUTORIAL_PARAM_RE.finditer(readme_txt):
        tpath = m.group(1)
        if not (repo_root / tpath).is_file():
          errors.append(f"{readme_rel}: cloudshell_tutorial target '{tpath}' does not exist")

      # Check active Cloud Shell tutorials.
      docs_sub = sdir / "docs"
      if docs_sub.is_dir():
        for tut in sorted(docs_sub.glob("cloudshell-tutorial*.md")):
          tut_rel = tut.relative_to(repo_root).as_posix()
          tut_txt = tut.read_text(encoding="utf-8")
          _check_prose_hygiene(tut_rel, tut_txt, errors, check_filler=True)
          if "shlib/" in tut_txt:
            errors.append(f"{tut_rel}: stale reference to removed shlib/")
          for wm in WALKTHROUGH_FILE_RE.finditer(tut_txt):
            fp = wm.group(1)
            if not (repo_root / fp).exists() and not (sdir / fp).exists():
              errors.append(f"{tut_rel}: walkthrough-editor-open-file target '{fp}' does not exist")

    # Verify build-time rendered portal markdown has zero unresolved relative links or anchors.
    assets: dict[str, Path] = {}
    rendered = mkdocs_samples_hook.render_sample_page(s, lenses_meta, repo_root, path_to_id, assets)
    if s.get("video_url") and s["video_url"] not in rendered:
      errors.append(f"{readme_rel}: rendered portal page dropped video_url '{s['video_url']}'")

    rendered_no_code = _strip_fenced_code(rendered)
    headings = {_slugify(m.group(1)) for m in re.finditer(r"(?m)^#{1,6}\s+(.+)$", rendered_no_code)}
    hrefs_to_check: list[str] = []
    for nm in NESTED_IMG_LINK_RE.finditer(rendered_no_code):
      hrefs_to_check.extend([nm.group(1), nm.group(2)])
    for m in MD_LINK_RE.finditer(rendered_no_code):
      hrefs_to_check.append(m.group(2))
    for href in hrefs_to_check:
      if href.startswith(("http://", "https://", "mailto:", "data:")):
        continue
      if href.startswith("#"):
        if href[1:] not in headings:
          errors.append(f"{readme_rel}: broken internal anchor '{href}' in rendered portal page")
        continue
      if href.startswith("_assets/"):
        if f"samples/{href}" not in assets:
          errors.append(f"{readme_rel}: unresolved local asset '{href}' in rendered portal page")
        continue
      if href.endswith(".md") or ".md#" in href:
        target_id = href.split("#")[0][:-3]
        if target_id not in {x["id"] for x in items}:
          errors.append(f"{readme_rel}: broken sibling sample link '{href}'")
        continue
      errors.append(f"{readme_rel}: unresolved relative link '{href}' in rendered portal page")

  return errors


def main(argv: list[str] | None = None) -> int:
  parser = argparse.ArgumentParser(
      description="Verify apigee-samples documentation standards and single-source rendering."
  )
  parser.add_argument("--repo-root", default=".", help="Path to repository root (default: .)")
  args = parser.parse_args(argv)
  repo_root = Path(args.repo_root).resolve()
  errors = check_repo(repo_root)
  if errors:
    for err in errors:
      print(f"[ERROR] {err}", file=sys.stderr)
    print(f"Documentation quality check failed with {len(errors)} error(s).", file=sys.stderr)
    return 1
  print("Documentation quality check passed (0 errors).")
  return 0


if __name__ == "__main__":
  sys.exit(main())
