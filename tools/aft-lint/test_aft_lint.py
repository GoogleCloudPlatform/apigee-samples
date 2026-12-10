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

"""Unit tests for tools/aft-lint/aft_lint.py."""

from __future__ import annotations

import tempfile
import textwrap
import unittest
from pathlib import Path

import aft_lint


def _write(base: Path, rel: str, content: str) -> Path:
  path = base / rel
  path.parent.mkdir(parents=True, exist_ok=True)
  path.write_text(textwrap.dedent(content).lstrip("\n"), encoding="utf-8")
  return path


class AftLintTest(unittest.TestCase):

  def _rule_ids(self, findings: list[aft_lint.Finding]) -> set[str]:
    return {f.rule_id for f in findings}

  def test_clean_aft_template_passes(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "demo/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: demo
          type: template
          features:
            - features/demo.yaml
          endpoints:
            - name: default
              basePath: /v1/samples/demo
              routes:
                - name: NoRoute
          """,
      )
      _write(
          root,
          "demo/features/demo.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: demo
          type: feature
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: AM-Respond
          policies:
            - name: AM-Respond
              type: AssignMessage
              content:
                AssignMessage:
                  metadata:
                    async: 'false'
                    continueOnError: 'false'
                    enabled: 'true'
                    name: AM-Respond
                  Set:
                    Payload:
                      metadata:
                        contentType: application/json
                      _text: '{"ok":true}'
                  AssignTo:
                    metadata:
                      createNew: 'true'
                      transport: http
                      type: response
          """,
      )
      findings = aft_lint.lint_aft_template(tmpl, root)
      self.assertEqual(findings, [])

  def test_catches_aft001_aft003_bn010_bn005_ex001_pd001_td004(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "broken/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: broken
          type: template
          features:
            - features/broken.yaml
          endpoints:
            - name: default
              basePath: /invalid/path
              routes:
                - name: bad-route
                  target: missing-target
          """,
      )
      _write(
          root,
          "broken/features/broken.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: broken
          type: feature
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: MissingPolicy
              - name: PreFlow
                mode: Response
                steps: []
            postClientFlow:
              name: PostClientFlow
              mode: Response
              steps: []
          targets:
            - name: empty-target
          policies:
            - name: OrphanPolicy
              type: AssignMessage
              content:
                AssignMessage:
                  metadata:
                    async: false
          """,
      )
      findings = aft_lint.lint_aft_template(tmpl, root)
      rules = self._rule_ids(findings)
      for expected in ("AFT-001", "AFT-003", "AFT-005", "BN005", "BN010", "EX-001", "PD001", "TD004"):
        self.assertIn(expected, rules, f"Expected {expected} in {rules}")

      findings_skip = aft_lint.lint_aft_template(tmpl, root, skip_ex001=True)
      self.assertNotIn("EX-001", self._rule_ids(findings_skip))

  def test_catches_equal_priority_and_uid_param_drift(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "prio/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: prio
          type: template
          parameters:
            - name: TargetUrl
              default: https://example.com
          features:
            - features/f1.yaml
            - features/f2.yaml
          endpoints:
            - name: default
              basePath: /v1/samples/prio
              routes:
                - name: NoRoute
          """,
      )
      _write(
          root,
          "prio/features/f1.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: f1
          type: feature
          uid: feat1
          priority: 10
          parameters:
            - name: TargetUrl
              default: https://example.com
          """,
      )
      _write(
          root,
          "prio/features/f2.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: f2
          type: feature
          priority: 10
          """,
      )
      rules = self._rule_ids(aft_lint.lint_aft_template(tmpl, root))
      self.assertIn("AFT-002", rules)
      self.assertIn("AFT-004", rules)

  def test_catches_security_performance_and_js_rules(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "sec/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: sec
          type: template
          features:
            - features/sec.yaml
          endpoints:
            - name: default
              basePath: /v1/samples/sec
              routes:
                - name: NoRoute
          """,
      )
      _write(
          root,
          "sec/features/sec.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: sec
          type: feature
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: VA-Key
                  - name: CORS-Bad
                  - name: JS-Slow
                  - name: AM-Reflect
            eventFlow:
              steps: []
          resources:
            - name: slow.js
              type: jsc
              content: "var x = context.proxyRequest.content.asJSON;"
          policies:
            - name: VA-Key
              type: VerifyAPIKey
              content:
                VerifyAPIKey:
                  metadata:
                    continueOnError: 'true'
            - name: CORS-Bad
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
          """,
      )
      rules = self._rule_ids(aft_lint.lint_aft_template(tmpl, root))
      for expected in ("AFT-007", "SEC-001", "SEC-003", "SEC-005", "PERF-001", "JS-001"):
        self.assertIn(expected, rules, f"Expected {expected} in {rules}")

  def test_catches_sec006_jsonpath_whitespace(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "badjp/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: badjp
          type: template
          features:
            - features/badjp.yaml
          endpoints:
            - name: default
              basePath: /v1/samples/badjp
              routes:
                - name: NoRoute
          """,
      )
      _write(
          root,
          "badjp/features/badjp.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: badjp
          type: feature
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: SMR-Bad
          policies:
            - name: SMR-Bad
              type: SanitizeModelResponse
              content:
                SanitizeModelResponse:
                  metadata:
                    async: 'false'
                    continueOnError: 'false'
                    enabled: 'true'
                    name: SMR-Bad
                  LLMResponseSource: "{jsonPath('$.text', response.event.current.data, true)}"
          """,
      )
      rules = self._rule_ids(aft_lint.lint_aft_template(tmpl, root))
      self.assertIn("SEC-006", rules)

  def test_catches_extended_aft_and_security_rules(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "ext/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: ext
          type: template
          proxyOperationMode:
            value: MCP
          features:
            - features/ext.yaml
          endpoints:
            - name: default
              basePath: /v1/samples/ext
              routes:
                - name: default
                  target: default
          targets:
            - name: default
              url: https://example.com
          """,
      )
      _write(
          root,
          "ext/features/ext.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: ext
          type: feature
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: VA-Key
                  - name: PP-Parse
                  - name: FC-Empty
                  - name: AM-Nested
            defaultFaultRule:
              name: dfr
              alwaysEnforce: true
              steps:
                - name: RF-InFaultRule
          defaultTarget:
            httpTargetConnection:
              URL: https://example.com
              SSLInfo:
                Enabled: 'true'
                IgnoreValidationErrors: 'true'
          policies:
            - name: VA-Key
              type: VerifyAPIKey
              content:
                VerifyAPIKey:
                  metadata:
                    name: WrongName
            - name: PP-Parse
              type: ParsePayload
              content:
                ParsePayload:
                  metadata:
                    name: PP-Parse
            - name: FC-Empty
              type: FlowCallout
              content:
                FlowCallout:
                  metadata:
                    name: FC-Empty
            - name: AM-Nested
              type: AssignMessage
              content:
                AssignMessage:
                  metadata:
                    name: AM-Nested
                  AssignVariable:
                    Name: model
                    Template: "{firstnonnull(jsonPath('$.model',request.content,true),'default')}"
            - name: RF-InFaultRule
              type: RaiseFault
              content:
                RaiseFault:
                  metadata:
                    name: RF-InFaultRule
          """,
      )
      rules = self._rule_ids(aft_lint.lint_aft_template(tmpl, root))
      for expected in ("AFT-008", "AFT-009", "AFT-010", "SEC-007", "SEC-008", "SEC-009"):
        self.assertIn(expected, rules, f"Expected {expected} in {rules}")

  def test_catches_sec010_oauth_quota_prefix_mismatch(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "oauthq/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: oauthq
          type: template
          features:
            - features/oauthq.yaml
          endpoints:
            - name: default
              basePath: /v1/samples/oauthq
              routes:
                - name: NoRoute
          """,
      )
      _write(
          root,
          "oauthq/features/oauthq.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: oauthq
          type: feature
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: OA-Verify
                  - name: LTQ-User
          policies:
            - name: OA-Verify
              type: OAuthV2
              content:
                OAuthV2:
                  metadata:
                    name: OA-Verify
                  Operation: VerifyAccessToken
            - name: LTQ-User
              type: LLMTokenQuota
              content:
                LLMTokenQuota:
                  metadata:
                    name: LTQ-User
                  Allow:
                    metadata:
                      countRef: verifyapikey.VA-Key.apiproduct.developer.llmQuota.limit
          """,
      )
      rules = self._rule_ids(aft_lint.lint_aft_template(tmpl, root))
      self.assertIn("SEC-010", rules)

  def test_catches_duplicate_policy_sec003_scope_and_cross_feature_sec009(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      tmpl = _write(
          root,
          "multi/template.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: multi
          type: template
          proxyOperationMode:
            value: MCP
          features:
            - features/auth.yaml
            - features/mcp.yaml
          endpoints:
            - name: default
              basePath: /v1/samples/multi
              routes:
                - name: NoRoute
          """,
      )
      _write(
          root,
          "multi/features/auth.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: auth
          type: feature
          priority: 10
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: VA-Key
              - name: OtherFlow
                mode: Request
                steps:
                  - name: RF-Unrelated
          policies:
            - name: VA-Key
              type: VerifyAPIKey
              content:
                VerifyAPIKey:
                  metadata:
                    continueOnError: 'true'
                    name: VA-Key
            - name: RF-Unrelated
              type: RaiseFault
              content:
                RaiseFault:
                  metadata:
                    name: RF-Unrelated
            - name: AM-Dup
              type: AssignMessage
              content:
                AssignMessage:
                  metadata:
                    name: AM-Dup
          """,
      )
      _write(
          root,
          "multi/features/mcp.yaml",
          """
          gateway: apigee
          schemaVersion: 1.0.0
          name: mcp
          type: feature
          priority: 20
          defaultEndpoint:
            flows:
              - name: PreFlow
                mode: Request
                steps:
                  - name: PP-Parse
                  - name: AM-Dup
          policies:
            - name: PP-Parse
              type: ParsePayload
              content:
                ParsePayload:
                  metadata:
                    name: PP-Parse
            - name: AM-Dup
              type: AssignMessage
              content:
                AssignMessage:
                  metadata:
                    name: AM-Dup
          """,
      )
      findings = aft_lint.lint_aft_template(tmpl, root)
      rules = self._rule_ids(findings)
      self.assertIn("AFT-006", rules)
      self.assertIn("SEC-009", rules)
      sec003 = [f for f in findings if f.rule_id == "SEC-003"]
      self.assertEqual(len(sec003), 1)
      self.assertEqual(sec003[0].severity, "error")

  def test_xml_bundle_lint(self) -> None:
    with tempfile.TemporaryDirectory() as tmp:
      root = Path(tmp)
      _write(
          root,
          "legacy/apiproxy/proxies/default.xml",
          """
          <ProxyEndpoint name="default">
            <PreFlow name="PreFlow">
              <Request>
                <Step><Name>Missing-Pol</Name></Step>
                <Step><Name>VA-FailOpen</Name></Step>
              </Request>
            </PreFlow>
            <DefaultFaultRule name="dfr">
              <Step><Name>RF-Bad</Name></Step>
            </DefaultFaultRule>
            <HTTPProxyConnection><BasePath>/bad/path</BasePath></HTTPProxyConnection>
            <RouteRule name="default"><TargetEndpoint>missing</TargetEndpoint></RouteRule>
          </ProxyEndpoint>
          """,
      )
      _write(
          root,
          "legacy/apiproxy/targets/backend.xml",
          """
          <TargetEndpoint name="backend">
            <HTTPTargetConnection>
              <URL>https://example.com</URL>
              <SSLInfo>
                <Enabled>true</Enabled>
                <IgnoreValidationErrors>true</IgnoreValidationErrors>
              </SSLInfo>
            </HTTPTargetConnection>
          </TargetEndpoint>
          """,
      )
      _write(
          root,
          "legacy/apiproxy/policies/Unused.xml",
          """<AssignMessage name="Unused"/>""",
      )
      _write(
          root,
          "legacy/apiproxy/policies/VA-FailOpen.xml",
          """<VerifyAPIKey name="VA-FailOpen" continueOnError="true"/>""",
      )
      _write(
          root,
          "legacy/apiproxy/policies/RF-Bad.xml",
          """<RaiseFault name="RF-Bad"/>""",
      )
      rules = self._rule_ids(aft_lint.lint_xml_bundle(root / "legacy" / "apiproxy", root))
      for expected in ("EX-001", "PD001", "BN010", "BN005", "SEC-003", "SEC-007", "SEC-008"):
        self.assertIn(expected, rules, f"Expected {expected} in {rules}")


if __name__ == "__main__":
  unittest.main()
