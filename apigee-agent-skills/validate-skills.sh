#!/bin/bash
set -euo pipefail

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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v python3 >/dev/null 2>&1; then
  echo "Required command not found: python3" >&2
  exit 1
fi

python3 - "$SCRIPT_DIR" <<'EOF'
import os
import re
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path
import yaml

root = Path(sys.argv[1]).resolve()
skills_dir = root / "skills"
expected_skills = sorted([
    "apigee-aft-authoring",
    "apigee-apihub-integration",
    "apigee-ai-gateway",
    "apigee-deploy-and-ops",
    "apigee-performance-engineering",
    "apigee-proxy-review",
    "apigee-security-engineering",
])

actual_skills = sorted(p.name for p in skills_dir.iterdir() if p.is_dir())
assert actual_skills == expected_skills, f"Expected {expected_skills}, got {actual_skills}"

bad_patterns = [
    ("internal repo ref", re.compile(r"/google/src/files|/google/src/cloud")),
    ("personal home path", re.compile(r"/usr/local/google/home/|/Users/")),
    ("broken legacy ref", re.compile(r"\.\./authentication/overview\.md")),
    ("em/en dash", re.compile(r"[\u2013\u2014]")),
]

name_re = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")

for skill in expected_skills:
    sdir = skills_dir / skill
    sfile = sdir / "SKILL.md"
    assert sfile.is_file(), f"Missing {sfile}"
    txt = sfile.read_text(encoding="utf-8")
    assert txt.startswith("---\n"), f"{skill}/SKILL.md missing YAML frontmatter"
    parts = txt.split("---\n", 2)
    assert len(parts) == 3, f"{skill}/SKILL.md malformed YAML frontmatter"
    fm = yaml.safe_load(parts[1])
    assert isinstance(fm, dict), f"{skill}/SKILL.md frontmatter must be a mapping"
    assert fm.get("name") == skill, f"{skill}/SKILL.md frontmatter name '{fm.get('name')}' != folder '{skill}'"
    assert name_re.match(skill), f"Skill folder '{skill}' violates agentskills.io kebab-case naming"
    assert fm.get("description") and len(str(fm["description"])) >= 20, f"{skill}/SKILL.md description too short"

    line_count = len(txt.splitlines())
    assert line_count <= 220, f"{skill}/SKILL.md exceeds progressive-disclosure limit ({line_count} > 220 lines)"

    # Validate relative markdown links and sanitization across all markdown files in skill
    for md in sorted(sdir.rglob("*.md")):
        md_txt = md.read_text(encoding="utf-8")
        assert md_txt.endswith("\n"), f"Missing trailing newline: {md}"
        for label, pat in bad_patterns:
            if pat.search(md_txt):
                raise AssertionError(f"Sanitization violation ({label}) in {md.relative_to(root)}")
        cleaned = re.sub(r"```[\s\S]*?```", "", md_txt)
        for m in re.finditer(r"\]\(([^)\s#]+)(?:#[^)]*)?\)", cleaned):
            target = m.group(1)
            if target.startswith(("http://", "https://", "mailto:")):
                continue
            resolved = (md.parent / target).resolve()
            assert resolved.exists(), f"Broken relative link '{target}' in {md.relative_to(root)}"

# Verify bundled aft_lint.py catches planted AFT, security, and performance bugs
linter = skills_dir / "apigee-proxy-review" / "scripts" / "aft_lint.py"
assert linter.is_file(), "Missing bundled apigee-proxy-review/scripts/aft_lint.py"

canonical_linter = root.parent / "tools" / "aft-lint" / "aft_lint.py"
if canonical_linter.is_file():
    assert linter.read_bytes() == canonical_linter.read_bytes(), (
        "Bundled apigee-proxy-review/scripts/aft_lint.py drifted from tools/aft-lint/aft_lint.py"
    )

with tempfile.TemporaryDirectory() as tmp:
    troot = Path(tmp)
    (troot / "features").mkdir(parents=True)
    (troot / "template.yaml").write_text(textwrap.dedent("""
        gateway: apigee
        schemaVersion: 1.0.0
        name: planted-bugs
        type: template
        features:
          - features/bugs.yaml
        endpoints:
          - name: default
            basePath: /v1/planted
            routes:
              - name: NoRoute
    """).lstrip(), encoding="utf-8")
    (troot / "features" / "bugs.yaml").write_text(textwrap.dedent("""
        gateway: apigee
        schemaVersion: 1.0.0
        name: bugs
        type: feature
        defaultEndpoint:
          flows:
            - name: PreFlow
              mode: Request
              steps:
                - name: VA-FailOpen
                - name: CORS-Wildcard
                - name: JS-Slow
                - name: AM-Reflect
                - name: AM-BadJsonPath
          postClientFlow:
            name: PostClientFlow
            mode: Response
            steps: []
          defaultFaultRule:
            name: dfr
            alwaysEnforce: true
            steps:
              - name: RF-InFaultRule
        policies:
          - name: VA-FailOpen
            type: VerifyAPIKey
            content:
              VerifyAPIKey:
                metadata:
                  continueOnError: 'true'
          - name: CORS-Wildcard
            type: CORS
            content:
              CORS:
                AllowOrigins: '*'
                AllowCredentials: true
          - name: JS-Slow
            type: Javascript
            content:
              Javascript:
                metadata:
                  timeLimit: '500'
          - name: AM-Reflect
            type: AssignMessage
            content:
              AssignMessage:
                Set:
                  Payload:
                    _text: '{"ok":true}'
          - name: AM-BadJsonPath
            type: AssignMessage
            content:
              AssignMessage:
                AssignVariable:
                  Name: bad_val
                  Template: "{jsonPath('$.id', request.content, true)}"
          - name: RF-InFaultRule
            type: RaiseFault
            content:
              RaiseFault:
                metadata:
                  name: RF-InFaultRule
    """).lstrip(), encoding="utf-8")

    proc = subprocess.run(
        [sys.executable, str(linter), "--skip-ex001", "--format", "json", str(troot)],
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 1, f"Expected aft_lint.py to fail on planted bugs, got rc={proc.returncode}"
    import json
    report = json.loads(proc.stdout)
    found_rules = {f["rule_id"] for f in report["findings"]}
    for expected_rule in ("AFT-003", "SEC-001", "SEC-003", "SEC-005", "SEC-006", "SEC-007", "PERF-001"):
        assert expected_rule in found_rules, f"aft_lint.py missed planted rule {expected_rule} (got {found_rules})"

print(f"All {len(expected_skills)} Apigee Agent Skills passed agentskills.io, sanitization, link, and planted-bug checks.")
EOF
