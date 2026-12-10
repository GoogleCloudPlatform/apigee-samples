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

"""Unit tests for tools/catalog/build_catalog.py."""

from __future__ import annotations

import json
import tempfile
import textwrap
import unittest
from pathlib import Path

import build_catalog
import mkdocs_samples_hook


def _write(base: Path, rel: str, content: str) -> Path:
  p = base / rel
  p.parent.mkdir(parents=True, exist_ok=True)
  p.write_text(textwrap.dedent(content).lstrip("\n"), encoding="utf-8")
  return p


class BuildCatalogTest(unittest.TestCase):

  def test_build_and_check_roundtrip(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      _write(root, "demo-a/docs/cloudshell-tutorial.md", "# Demo A Tutorial\n")
      _write(root, "demo-a/images/arch.png", "PNGDATA")
      _write(root, "demo-a/demo.ipynb", "{}\n")
      _write(
          root,
          "demo-a/README.md",
          """
          # Demo A

          [![Arch](./images/arch.png)](demo.ipynb)
          See [deploy.sh](./deploy.sh) and [Demo Old](../demo-old/README.md).
          """,
      )
      _write(root, "demo-a/deploy.sh", "#!/bin/bash\n")
      _write(root, "demo-a/clean-up.sh", "#!/bin/bash\n")
      _write(root, "demo-a/test/smoke.sh", "#!/bin/bash\n")
      _write(
          root,
          "demo-a/metadata.yaml",
          """
          id: demo-a
          title: Demo A
          summary: Minimal demo sample.
          status: active
          scope: functional-reference
          lenses: [security]
          platforms:
            apigee_x: true
            apigee_hybrid: true
            compatibility_note: Works on Apigee X and Apigee Hybrid.
          format: aft-yaml
          submodules: [core-proxy]
          policies: [VerifyAPIKey]
          deploy_script: deploy.sh
          cleanup_script: clean-up.sh
          smoke_test: test/smoke.sh
          """,
      )
      _write(root, "demo-old/README.md", "# Old\n")
      _write(
          root,
          "demo-old/metadata.yaml",
          """
          id: demo-old
          title: Demo Old
          summary: Deprecated demo.
          status: deprecated
          superseded_by: demo-a
          scope: functional-reference
          lenses: [security]
          platforms:
            apigee_x: true
            apigee_hybrid: false
            compatibility_note: Apigee X only.
          format: xml-proxy
          submodules: [core-proxy]
          policies: []
          """,
      )
      _write(
          root,
          "docs/lenses/security.md",
          """
          # Security

          <!-- BEGIN TRACK CTA: security -->
          <!-- END TRACK CTA: security -->
          """,
      )

      self.assertEqual(build_catalog.build(root, check_only=False), 0)
      self.assertEqual(build_catalog.build(root, check_only=True), 0)

      cat = json.loads((root / "docs/assets/catalog.json").read_text(encoding="utf-8"))
      self.assertEqual(cat["active_samples"], 1)
      self.assertEqual(cat["deprecated_samples"], 1)
      self.assertEqual(cat["samples"][0]["cloudshell_tutorial"], "demo-a/docs/cloudshell-tutorial.md")

      llms = (root / "docs/llms.txt").read_text(encoding="utf-8")
      self.assertIn("demo-a", llms)
      self.assertIn("demo-old -> use demo-a", llms)

      sec_md = (root / "docs/lenses/security.md").read_text(encoding="utf-8")
      self.assertIn("Explore all 1 Security sample", sec_md)
      self.assertIn("../../samples/?track=security", sec_md)

      # Verify mkdocs_samples_hook renders relative images, source files, and sibling links cleanly.
      path_to_id = {(root / s["path"]).resolve(): s["id"] for s in cat["samples"]}
      assets: dict[str, Path] = {}
      rendered = mkdocs_samples_hook.render_sample_page(
          cat["samples"][0], cat["lenses"], root, path_to_id, assets
      )
      self.assertIn("_assets/demo-a/demo-a/images/arch.png", rendered)
      self.assertIn("https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/demo-a/demo.ipynb", rendered)
      self.assertIn("https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/demo-a/deploy.sh", rendered)
      self.assertIn("demo-old.md", rendered)
      self.assertIn("samples/_assets/demo-a/demo-a/images/arch.png", assets)

  def test_catches_missing_script_and_bad_superseded_by(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      _write(root, "broken/README.md", "# Broken\n")
      _write(
          root,
          "broken/metadata.yaml",
          """
          id: broken
          title: Broken
          summary: Bad metadata.
          status: deprecated
          superseded_by: nonexistent
          scope: functional-reference
          lenses: [security]
          platforms:
            apigee_x: true
            apigee_hybrid: true
            compatibility_note: Works on both.
          format: aft-yaml
          deploy_script: missing.sh
          """,
      )
      _, errors = build_catalog.load_and_validate_catalog(root)
      self.assertTrue(any("missing.sh" in e for e in errors))
      self.assertTrue(any("nonexistent" in e for e in errors))


if __name__ == "__main__":
  unittest.main()
