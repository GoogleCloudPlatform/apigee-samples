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

"""Unit tests for tools/catalog/check_docs_quality.py."""

from __future__ import annotations

import tempfile
import textwrap
import unittest
from pathlib import Path

import check_docs_quality


def _write(base: Path, rel: str, content: str) -> Path:
  p = base / rel
  p.parent.mkdir(parents=True, exist_ok=True)
  p.write_text(textwrap.dedent(content).lstrip("\n"), encoding="utf-8")
  return p


def _make_clean_repo(root: Path) -> None:
  _write(root, "README.md", "# Apigee Samples\n\nClean overview.\n")
  _write(root, "docs/samples/index.md", "# Sample Explorer\n")
  _write(root, "docs/lenses/security.md", "# Security\n\nSee [demo-a](../samples/demo-a.md).\n")
  _write(root, "demo-a/env.sh", "export PROJECT=test\n")
  _write(root, "demo-a/deploy.sh", "#!/bin/bash\n")
  _write(
      root,
      "demo-a/docs/cloudshell-tutorial.md",
      """
      # Demo A

      Open <walkthrough-editor-open-file filePath="demo-a/env.sh">env.sh</walkthrough-editor-open-file>.

      ## Summary

      You have deployed Demo A.
      """,
  )
  _write(
      root,
      "demo-a/README.md",
      """
      # Demo A

      Clean sample description.

      [![Demo A video walkthrough](https://img.youtube.com/vi/abc123/0.jpg)](https://www.youtube.com/watch?v=abc123)

      ## Quickstart with Cloud Shell

      [![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_tutorial=demo-a/docs/cloudshell-tutorial.md)
      """,
  )
  _write(
      root,
      "demo-a/metadata.yaml",
      """
      id: demo-a
      title: Demo A
      summary: Minimal demo sample.
      status: active
      scope: functional-reference
      lenses:
        - security
      platforms:
        apigee_x: true
        apigee_hybrid: true
        compatibility_note: Works on Apigee X and Apigee Hybrid.
      format: aft-yaml
      submodules:
        - core-proxy
      policies:
        - VerifyAPIKey
      deploy_script: deploy.sh
      video_url: https://www.youtube.com/watch?v=abc123
      """,
  )


class CheckDocsQualityTest(unittest.TestCase):

  def test_clean_repo_passes(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      _make_clean_repo(root)
      errors = check_docs_quality.check_repo(root)
      self.assertEqual(errors, [])

  def test_catches_doc_guardrail_violations(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      _make_clean_repo(root)
      # 1. Duplicate sample page under docs/samples/
      _write(root, "docs/samples/demo-a.md", "# Duplicate\n")
      # 2. Visible llms.txt reference + banned jargon in portal page
      _write(
          root,
          "docs/lenses/security.md",
          "# Security\n\nSee [llms.txt](../llms.txt) for Zero-Node Layer A brittle setup.\n",
      )
      # 3. Em-dash, placeholder Alt text, CloudShell typo, missing video_url sync, broken tutorial path
      _write(
          root,
          "demo-a/README.md",
          """
          # Demo A

          Uses CloudShell \u2014 awesome Google Cloud Apigee smoke test!

          [![Alt text](https://img.youtube.com/vi/abc123/0.jpg)](https://www.youtube.com/watch?v=abc123)

          ## (QuickStart) Setup using CloudShell

          [![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_tutorial=demo-a/docs/missing.md)
          """,
      )
      _write(
          root,
          "demo-a/docs/cloudshell-tutorial.md",
          """
          # Demo A

          Let's get started!

          Open <walkthrough-editor-open-file filePath="demo-a/nonexistent.sh">file</walkthrough-editor-open-file>.

          ## Congratulations
          """,
      )
      # Remove video_url from metadata.yaml
      meta = (root / "demo-a/metadata.yaml").read_text(encoding="utf-8")
      (root / "demo-a/metadata.yaml").write_text(
          meta.replace("video_url: https://www.youtube.com/watch?v=abc123\n", ""),
          encoding="utf-8",
      )

      errors = check_docs_quality.check_repo(root)
      joined = "\n".join(errors)
      self.assertIn("duplicate sample page", joined)
      self.assertIn("llms*.txt", joined)
      self.assertIn("zero-Node", joined)
      self.assertIn("brittle", joined)
      self.assertIn("em-dash", joined)
      self.assertIn("Alt text", joined)
      self.assertIn("CloudShell", joined)
      self.assertIn("lacks video_url", joined)
      self.assertIn("missing.md", joined)
      self.assertIn("nonexistent.sh", joined)
      self.assertIn("Let's get started!", joined)
      self.assertIn("smoke test", joined)
      self.assertIn("Google Cloud Apigee", joined)
      self.assertIn("Congratulations", joined)


if __name__ == "__main__":
  unittest.main()
