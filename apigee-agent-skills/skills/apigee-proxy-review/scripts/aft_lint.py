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

"""Zero-Node deterministic linter for Apigee Feature Templates (AFT YAML) and XML bundles.

Validates AFT schema and compiler traps (AFT-001..007), bundle referential graph
integrity (BN005, BN010, PD001, TD004), repository basePath conventions (EX-001),
and deterministic runtime security and performance invariants (SEC-*, PERF-*, JS-001).
"""

from __future__ import annotations

import argparse
import dataclasses
import json
import os
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

try:
  import yaml
except ImportError:
  print(
      "ERROR: PyYAML is required (install via 'pip install pyyaml' or system python3-yaml).",
      file=sys.stderr,
  )
  sys.exit(2)


EX001_REGEX = re.compile(r"/v\d+/samples/")
AUTH_POLICY_TYPES = frozenset({"VerifyAPIKey", "OAuthV2", "VerifyJWT", "VerifyIAM"})
SECRET_PATTERNS = (
    ("Google API key", re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b")),
    ("OpenAI/API key", re.compile(r"\bsk-[A-Za-z0-9]{20,}\b")),
    ("GitHub PAT", re.compile(r"\bgh[pousr]_[A-Za-z0-9]{20,}\b")),
    ("AWS access key", re.compile(r"\bAKIA[0-9A-Z]{16}\b")),
    ("Private key block", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
)
VALID_FLOW_MODES = frozenset({"Request", "Response"})


@dataclasses.dataclass
class Finding:
  rule_id: str
  severity: str  # "error" or "warning"
  path: str
  message: str

  def to_dict(self) -> dict[str, str]:
    return {
        "rule_id": self.rule_id,
        "severity": self.severity,
        "path": self.path,
        "message": self.message,
    }


def _rel(path: Path, base: Path) -> str:
  try:
    return path.relative_to(base).as_posix()
  except ValueError:
    return str(path)


def _as_list(value: Any) -> list[Any]:
  if value is None:
    return []
  if isinstance(value, list):
    return value
  return [value]


def _as_dict(value: Any) -> dict[str, Any]:
  return value if isinstance(value, dict) else {}


def _is_true(value: Any) -> bool:
  if isinstance(value, bool):
    return value
  return str(value).strip().lower() == "true"


def _collect_steps_from_endpoint_or_target(
    block: dict[str, Any],
    block_label: str,
    rel_path: str,
    findings: list[Finding],
    referenced_policies: set[str],
    normal_flow_policies: set[str],
    fault_rule_policies: set[str],
    request_step_sequences: list[tuple[str, list[str]]],
    check_default_post_client: bool = False,
    preflow_request_steps: list[tuple[int, int, str, list[str]]] | None = None,
    feature_priority: int = 0,
    feature_order: int = 0,
) -> None:
  if check_default_post_client and block.get("postClientFlow") is not None:
    findings.append(
        Finding(
            "AFT-003",
            "error",
            rel_path,
            "defaultEndpoint defines postClientFlow, which gcloud's AFT compiler silently drops; use an explicit endpoints: entry instead.",
        )
    )

  seen_flow_names: dict[str, str] = {}
  for flow in _as_list(block.get("flows")):
    if not isinstance(flow, dict):
      continue
    fname = str(flow.get("name", ""))
    mode = str(flow.get("mode", ""))
    if mode and mode not in VALID_FLOW_MODES:
      findings.append(
          Finding(
              "AFT-001",
              "error",
              rel_path,
              f"{block_label} flow '{fname}' has invalid mode '{mode}' (must be 'Request' or 'Response').",
          )
      )
    if fname and fname in seen_flow_names:
      prev_mode = seen_flow_names[fname]
      if prev_mode == mode:
        msg = f"Duplicate flow '{fname}' with mode '{mode}' in {block_label}."
      else:
        msg = (
            f"Duplicate flow name '{fname}' across modes '{prev_mode}' and '{mode}' in {block_label}; "
            "gcloud AFT emits duplicate XML elements instead of merging Request and Response, silently dropping one direction. "
            "Use PreFlow (Request) + PostFlow (Response) or distinct flow names."
        )
      findings.append(Finding("AFT-001", "error", rel_path, msg))
    if fname:
      seen_flow_names[fname] = mode

    step_names: list[str] = []
    for step in _as_list(flow.get("steps")):
      if isinstance(step, dict) and step.get("name"):
        step_name = str(step["name"])
        referenced_policies.add(step_name)
        normal_flow_policies.add(step_name)
        step_names.append(step_name)
    if step_names and mode in ("", "Request"):
      request_step_sequences.append((rel_path, step_names))
      if preflow_request_steps is not None and fname == "PreFlow":
        preflow_request_steps.append((feature_priority, feature_order, rel_path, step_names))

  for special_key in ("postClientFlow", "eventFlow"):
    special = block.get(special_key)
    if isinstance(special, dict):
      for step in _as_list(special.get("steps")):
        if isinstance(step, dict) and step.get("name"):
          step_name = str(step["name"])
          referenced_policies.add(step_name)
          normal_flow_policies.add(step_name)

  for fr in _as_list(block.get("faultRules")):
    if isinstance(fr, dict):
      for step in _as_list(fr.get("steps")):
        if isinstance(step, dict) and step.get("name"):
          step_name = str(step["name"])
          referenced_policies.add(step_name)
          fault_rule_policies.add(step_name)

  dfr = block.get("defaultFaultRule")
  if isinstance(dfr, dict):
    for step in _as_list(dfr.get("steps")):
      if isinstance(step, dict) and step.get("name"):
        step_name = str(step["name"])
        referenced_policies.add(step_name)
        fault_rule_policies.add(step_name)

  # SEC-008: SSLInfo.IgnoreValidationErrors='true' on httpTargetConnection
  http_conn = _as_dict(block.get("httpTargetConnection"))
  ssl_info = _as_dict(http_conn.get("SSLInfo"))
  if _is_true(ssl_info.get("IgnoreValidationErrors")):
    findings.append(
        Finding(
            "SEC-008",
            "error",
            rel_path,
            f"{block_label} sets httpTargetConnection.SSLInfo.IgnoreValidationErrors='true', disabling TLS certificate validation.",
        )
    )


def _scan_secrets_in_text(text: str, rel_path: str, findings: list[Finding]) -> None:
  for label, pat in SECRET_PATTERNS:
    if pat.search(text):
      findings.append(
          Finding(
              "SEC-004",
              "error",
              rel_path,
              f"Potential hardcoded secret detected ({label}).",
          )
      )


def _check_js_content(code: str, rel_path: str, findings: list[Finding]) -> None:
  _scan_secrets_in_text(code, rel_path, findings)
  if re.search(r"\.asJSON\b|\.asXML\b", code):
    findings.append(
        Finding(
            "JS-001",
            "warning",
            rel_path,
            "Rhino JS uses .asJSON or .asXML (triggers heavy heap/DOM allocation); parse via JSON.parse(context.getVariable(...)) instead.",
        )
    )


def _lint_policy_dict(
    policy: dict[str, Any],
    rel_path: str,
    is_noroute_only: bool,
    in_normal_flow: bool,
    followed_by_raise_fault: bool,
    findings: list[Finding],
) -> None:
  pname = str(policy.get("name", "<unnamed>"))
  ptype = str(policy.get("type", ""))
  content = _as_dict(policy.get("content"))
  body = _as_dict(content.get(ptype)) if ptype and ptype in content else {}
  if not body and len(content) == 1:
    body = _as_dict(next(iter(content.values())))

  metadata = _as_dict(body.get("metadata"))
  for bool_key in ("async", "continueOnError", "enabled"):
    if bool_key in metadata and isinstance(metadata[bool_key], bool):
      findings.append(
          Finding(
              "AFT-005",
              "warning",
              rel_path,
              f"Policy '{pname}' metadata.{bool_key} is an unquoted YAML boolean; quote as 'true'/'false' for consistent XML serialization.",
          )
      )

  # SEC-003: Auth policy fail-open risk
  if ptype in AUTH_POLICY_TYPES and _is_true(metadata.get("continueOnError")):
    sev = "warning" if followed_by_raise_fault else "error"
    findings.append(
        Finding(
            "SEC-003",
            sev,
            rel_path,
            f"Auth policy '{pname}' ({ptype}) sets continueOnError='true'; ensure fail-closed RaiseFault enforcement immediately follows.",
        )
    )

  # SEC-005: CORS wildcard + credentials
  if ptype == "CORS":
    allow_origins = str(body.get("AllowOrigins", "")).strip()
    allow_creds = _is_true(body.get("AllowCredentials"))
    if allow_origins == "*" and allow_creds:
      findings.append(
          Finding(
              "SEC-005",
              "error",
              rel_path,
              f"CORS policy '{pname}' combines AllowOrigins='*' with AllowCredentials=true.",
          )
      )

  # SEC-001: NoRoute loopback AssignMessage response without createNew="true" (normal flows only)
  if ptype == "AssignMessage" and is_noroute_only and in_normal_flow:
    set_block = _as_dict(body.get("Set"))
    assign_to = _as_dict(body.get("AssignTo"))
    assign_meta = _as_dict(assign_to.get("metadata"))
    assign_type = str(assign_meta.get("type", "")).strip().lower()
    create_new = _is_true(assign_meta.get("createNew"))
    sets_response_body = "Payload" in set_block or "StatusCode" in set_block
    if sets_response_body and (assign_type in ("", "response")) and not create_new:
      findings.append(
          Finding(
              "SEC-001",
              "warning",
              rel_path,
              f"Loopback (NoRoute) AssignMessage '{pname}' sets Payload/StatusCode without AssignTo createNew='true', which can reflect inbound request headers.",
          )
      )

  # AFT-010: policy.name mismatching content.<Type>.metadata.name
  meta_name = metadata.get("name")
  if meta_name is not None and str(meta_name).strip() and str(meta_name).strip() != pname:
    findings.append(
        Finding(
            "AFT-010",
            "error",
            rel_path,
            f"Policy '{pname}' declares mismatched metadata.name '{meta_name}'.",
        )
    )

  # AFT-009: FlowCallout missing SharedFlowBundle
  if ptype == "FlowCallout":
    sfb = body.get("SharedFlowBundle")
    if not sfb or not str(sfb).strip():
      findings.append(
          Finding(
              "AFT-009",
              "error",
              rel_path,
              f"FlowCallout policy '{pname}' is missing required SharedFlowBundle.",
          )
      )

  # SEC-006 & AFT-008: MessageTemplate jsonPath(...) comma whitespace and nested firstnonnull(jsonPath(...))
  def _check_template_strings(obj: Any) -> None:
    if isinstance(obj, str):
      if re.search(r"jsonPath\([^)]*,\s+[^)]+\)", obj):
        findings.append(
            Finding(
                "SEC-006",
                "error",
                rel_path,
                f"Policy '{pname}' ({ptype}) has whitespace after a comma in jsonPath(...); "
                "Apigee MessageTemplate treats leading spaces as part of the variable name and silently returns empty string.",
            )
        )
      if re.search(r"firstnonnull\([^}]*jsonPath\(", obj):
        findings.append(
            Finding(
                "AFT-008",
                "error",
                rel_path,
                f"Policy '{pname}' ({ptype}) nests jsonPath(...) inside firstnonnull(...); "
                "Apigee splits firstnonnull arguments on inner commas. Extract jsonPath into a prior AssignVariable first.",
            )
        )
    elif isinstance(obj, dict):
      for v in obj.values():
        _check_template_strings(v)
    elif isinstance(obj, list):
      for item in obj:
        _check_template_strings(item)

  _check_template_strings(body)

  # PERF-001: Javascript timeLimit
  if ptype == "Javascript":
    tl_raw = metadata.get("timeLimit")
    if tl_raw is None:
      findings.append(
          Finding(
              "PERF-001",
              "warning",
              rel_path,
              f"Javascript policy '{pname}' omits metadata.timeLimit (recommended <= 200 ms).",
          )
      )
    else:
      try:
        if int(str(tl_raw)) > 200:
          findings.append(
              Finding(
                  "PERF-001",
                  "warning",
                  rel_path,
                  f"Javascript policy '{pname}' sets timeLimit={tl_raw}ms (> 200ms risks starving message processor threads).",
              )
          )
      except ValueError:
        findings.append(
            Finding(
                "AFT-005",
                "error",
                rel_path,
                f"Javascript policy '{pname}' has non-integer timeLimit '{tl_raw}'.",
            )
        )


def lint_aft_template(
    template_path: Path, repo_root: Path, skip_ex001: bool = False
) -> list[Finding]:
  findings: list[Finding] = []
  rel_template = _rel(template_path, repo_root)

  try:
    raw_text = template_path.read_text(encoding="utf-8")
    tmpl = yaml.safe_load(raw_text)
  except Exception as exc:  # pylint: disable=broad-except
    findings.append(
        Finding("AFT-006", "error", rel_template, f"Failed to parse YAML: {exc}")
    )
    return findings

  _scan_secrets_in_text(raw_text, rel_template, findings)

  if not isinstance(tmpl, dict):
    findings.append(
        Finding("AFT-006", "error", rel_template, "Template YAML root must be a mapping.")
    )
    return findings

  if tmpl.get("gateway") != "apigee":
    findings.append(
        Finding("AFT-006", "error", rel_template, "Missing or invalid 'gateway: apigee'.")
    )
  if tmpl.get("type") != "template":
    findings.append(
        Finding("AFT-006", "error", rel_template, "Template file must declare 'type: template'.")
    )
  for req in ("schemaVersion", "name"):
    if not tmpl.get(req):
      findings.append(
          Finding("AFT-006", "error", rel_template, f"Missing required template field '{req}'.")
      )

  tmpl_params: set[str] = set()
  for p in _as_list(tmpl.get("parameters")):
    if isinstance(p, dict) and p.get("name"):
      tmpl_params.add(str(p["name"]))
    else:
      findings.append(
          Finding("AFT-002", "error", rel_template, "Template parameter entry is missing 'name'.")
      )

  endpoints: list[dict[str, Any]] = []
  targets: list[dict[str, Any]] = []
  defined_policies: dict[str, tuple[dict[str, Any], str]] = {}
  referenced_policies: set[str] = set()
  normal_flow_policies: set[str] = set()
  fault_rule_policies: set[str] = set()
  request_step_sequences: list[tuple[str, list[str]]] = []
  preflow_request_steps: list[tuple[int, int, str, list[str]]] = []
  seen_priorities: dict[int, str] = {}
  has_default_endpoint_event_flow = False

  for ep in _as_list(tmpl.get("endpoints")):
    if isinstance(ep, dict):
      endpoints.append(ep)
      _collect_steps_from_endpoint_or_target(
          ep, f"template endpoint '{ep.get('name', 'default')}'", rel_template, findings, referenced_policies, normal_flow_policies, fault_rule_policies, request_step_sequences, preflow_request_steps=preflow_request_steps, feature_priority=-1, feature_order=0
      )

  for tgt in _as_list(tmpl.get("targets")):
    if isinstance(tgt, dict):
      targets.append(tgt)
      _collect_steps_from_endpoint_or_target(
          tgt, f"template target '{tgt.get('name', 'default')}'", rel_template, findings, referenced_policies, normal_flow_policies, fault_rule_policies, request_step_sequences
      )

  features_list = _as_list(tmpl.get("features"))
  if not features_list:
    findings.append(
        Finding("AFT-006", "warning", rel_template, "Template declares no features.")
    )

  for feat_idx, feat_entry in enumerate(features_list, start=1):
    if isinstance(feat_entry, str):
      feat_rel = feat_entry
    elif isinstance(feat_entry, dict):
      feat_rel = str(feat_entry.get("path") or feat_entry.get("file") or "")
    else:
      feat_rel = ""

    if not feat_rel:
      findings.append(
          Finding("AFT-006", "error", rel_template, f"Invalid feature entry: {feat_entry!r}")
      )
      continue

    feat_path = (template_path.parent / feat_rel).resolve()
    rel_feat = _rel(feat_path, repo_root)

    if not feat_path.is_file():
      findings.append(
          Finding("AFT-006", "error", rel_template, f"Referenced feature file not found: {feat_rel}")
      )
      continue

    try:
      feat_raw = feat_path.read_text(encoding="utf-8")
      feat = yaml.safe_load(feat_raw)
    except Exception as exc:  # pylint: disable=broad-except
      findings.append(
          Finding("AFT-006", "error", rel_feat, f"Failed to parse feature YAML: {exc}")
      )
      continue

    _scan_secrets_in_text(feat_raw, rel_feat, findings)

    if not isinstance(feat, dict):
      findings.append(
          Finding("AFT-006", "error", rel_feat, "Feature YAML root must be a mapping.")
      )
      continue

    if feat.get("gateway") != "apigee" or feat.get("type") != "feature":
      findings.append(
          Finding("AFT-006", "error", rel_feat, "Feature must declare 'gateway: apigee' and 'type: feature'.")
      )

    # AFT-004: EqualPriorityConflict
    prio = feat.get("priority")
    feat_prio = 0
    if prio is not None:
      try:
        prio_int = int(prio)
        feat_prio = prio_int
        if prio_int in seen_priorities:
          findings.append(
              Finding(
                  "AFT-004",
                  "error",
                  rel_feat,
                  f"EqualPriorityConflict: priority {prio_int} collides with {seen_priorities[prio_int]}.",
              )
          )
        else:
          seen_priorities[prio_int] = rel_feat
      except ValueError:
        findings.append(
            Finding("AFT-005", "error", rel_feat, f"Feature priority must be an integer, got {prio!r}.")
        )

    # AFT-002: Feature parameter declarations and uid drift
    feat_uid = feat.get("uid")
    for p in _as_list(feat.get("parameters")):
      if not isinstance(p, dict) or not p.get("name"):
        findings.append(
            Finding("AFT-002", "error", rel_feat, "Feature parameter entry is missing 'name'.")
        )
        continue
      pname = str(p["name"])
      if feat_uid and tmpl_params and pname in tmpl_params and f"{feat_uid}.{pname}" not in tmpl_params:
        findings.append(
            Finding(
                "AFT-002",
                "warning",
                rel_feat,
                f"Feature sets uid='{feat_uid}' and declares parameter '{pname}'; template parameters may need '{feat_uid}.{pname}' to avoid uid parameter drift.",
            )
        )

    # Endpoints & defaultEndpoint
    if isinstance(feat.get("defaultEndpoint"), dict):
      de = feat["defaultEndpoint"]
      _collect_steps_from_endpoint_or_target(
          de, "defaultEndpoint", rel_feat, findings, referenced_policies, normal_flow_policies, fault_rule_policies, request_step_sequences, check_default_post_client=True, preflow_request_steps=preflow_request_steps, feature_priority=feat_prio, feature_order=feat_idx
      )
      if de.get("eventFlow") is not None:
        has_default_endpoint_event_flow = True

    for ep in _as_list(feat.get("endpoints")):
      if isinstance(ep, dict):
        endpoints.append(ep)
        _collect_steps_from_endpoint_or_target(
            ep, f"endpoint '{ep.get('name', 'default')}'", rel_feat, findings, referenced_policies, normal_flow_policies, fault_rule_policies, request_step_sequences, preflow_request_steps=preflow_request_steps, feature_priority=feat_prio, feature_order=feat_idx
        )

    if isinstance(feat.get("defaultTarget"), dict):
      _collect_steps_from_endpoint_or_target(
          feat["defaultTarget"], "defaultTarget", rel_feat, findings, referenced_policies, normal_flow_policies, fault_rule_policies, request_step_sequences
      )

    for tgt in _as_list(feat.get("targets")):
      if isinstance(tgt, dict):
        targets.append(tgt)
        _collect_steps_from_endpoint_or_target(
            tgt, f"target '{tgt.get('name', 'default')}'", rel_feat, findings, referenced_policies, normal_flow_policies, fault_rule_policies, request_step_sequences
        )

    for pol in _as_list(feat.get("policies")):
      if isinstance(pol, dict) and pol.get("name"):
        pol_name = str(pol["name"])
        if pol_name in defined_policies:
          findings.append(
              Finding(
                  "AFT-006",
                  "error",
                  rel_feat,
                  f"Duplicate policy name '{pol_name}' (already defined in {defined_policies[pol_name][1]}).",
              )
          )
        else:
          defined_policies[pol_name] = (pol, rel_feat)

    # Inline JS resources in feature YAML or referenced resource files
    for res in _as_list(feat.get("resources")):
      if not isinstance(res, dict):
        continue
      rtype = str(res.get("type", "")).lower()
      if rtype == "jsc":
        if isinstance(res.get("content"), str):
          _check_js_content(res["content"], f"{rel_feat}#resource:{res.get('name', '')}", findings)
        elif isinstance(res.get("file"), str):
          res_file = (feat_path.parent / res["file"]).resolve()
          if not res_file.is_file():
            findings.append(
                Finding("AFT-006", "error", rel_feat, f"Referenced JS resource file missing: {res['file']}")
            )
          else:
            _check_js_content(res_file.read_text(encoding="utf-8"), _rel(res_file, repo_root), findings)

  # AFT-007: Streaming awareness on defaultEndpoint
  if has_default_endpoint_event_flow:
    findings.append(
        Finding(
            "AFT-007",
            "warning",
            rel_template,
            "defaultEndpoint uses eventFlow; gcloud AFT omits ProxyEndpoint HTTPProxyConnection.Properties (verify streaming properties if required).",
        )
    )

  # EX-001 & PD001: Endpoints basePath & route target integrity
  target_names = {str(t.get("name")) for t in targets if t.get("name")}
  all_routes: list[dict[str, Any]] = []
  for ep in endpoints:
    bp = ep.get("basePath")
    if bp and not skip_ex001 and not EX001_REGEX.search(str(bp)):
      findings.append(
          Finding(
              "EX-001",
              "error",
              rel_template,
              f"ProxyEndpoint '{ep.get('name', 'default')}' basePath '{bp}' does not match '/v<N>/samples/' convention.",
          )
      )
    for route in _as_list(ep.get("routes")):
      if isinstance(route, dict):
        all_routes.append(route)
        rtgt = route.get("target")
        if rtgt and str(rtgt) not in target_names:
          findings.append(
              Finding(
                  "PD001",
                  "error",
                  rel_template,
                  f"Route '{route.get('name', '')}' references undefined target '{rtgt}' (defined: {sorted(target_names)}).",
              )
          )

  # TD004: Target connection completeness
  for tgt in targets:
    http_conn = _as_dict(tgt.get("httpTargetConnection"))
    local_conn = _as_dict(tgt.get("localTargetConnection"))
    has_conn = bool(
        tgt.get("url")
        or tgt.get("loadBalancer")
        or tgt.get("servers")
        or tgt.get("path")
        or http_conn.get("URL")
        or http_conn.get("LoadBalancer")
        or http_conn.get("Path")
        or local_conn.get("Path")
        or local_conn.get("APIProxy")
    )
    if not has_conn:
      findings.append(
          Finding(
              "TD004",
              "error",
              rel_template,
              f"Target '{tgt.get('name', 'default')}' has no url, httpTargetConnection, loadBalancer/servers, or localTargetConnection.",
          )
      )

  # BN010: Dangling policy references
  for ref in sorted(referenced_policies):
    if ref not in defined_policies:
      findings.append(
          Finding(
              "BN010",
              "error",
              rel_template,
              f"Step references undefined policy '{ref}'.",
          )
      )

  # BN005: Unattached policies
  for pname, (_pol, rel_feat) in sorted(defined_policies.items()):
    if pname not in referenced_policies:
      findings.append(
          Finding(
              "BN005",
              "warning",
              rel_feat,
              f"Policy '{pname}' is defined but never attached to any flow or fault rule.",
          )
      )

  # Policy-level deterministic security & performance checks
  is_noroute_only = bool(all_routes) and all(not r.get("target") for r in all_routes) and not targets
  has_verify_api_key = any(str(pol.get("type", "")) == "VerifyAPIKey" for pol, _ in defined_policies.values())
  has_oauth_verify_token = any(
      str(pol.get("type", "")) == "OAuthV2"
      and str(_as_dict(_as_dict(pol.get("content")).get("OAuthV2")).get("Operation", "")).strip() == "VerifyAccessToken"
      for pol, _ in defined_policies.values()
  )
  # Combine PreFlow request steps across priority-sorted features for cross-feature order checks
  merged_preflow_steps: list[str] = []
  for _, _, _, steps in sorted(preflow_request_steps, key=lambda item: (item[0], item[1])):
    merged_preflow_steps.extend(steps)
  all_request_sequences = list(request_step_sequences)
  if len(preflow_request_steps) > 1 and merged_preflow_steps:
    all_request_sequences.append((rel_template, merged_preflow_steps))

  def _followed_by_raise_fault(policy_name: str) -> bool:
    for _, step_names in all_request_sequences:
      for idx, step_name in enumerate(step_names):
        if step_name == policy_name:
          for later in step_names[idx + 1 :]:
            later_pol = defined_policies.get(later)
            if later_pol and str(later_pol[0].get("type", "")) == "RaiseFault":
              return True
    return False

  for pname, (pol, rel_feat) in defined_policies.items():
    ptype = str(pol.get("type", ""))
    _lint_policy_dict(
        pol,
        rel_feat,
        is_noroute_only,
        pname in normal_flow_policies,
        _followed_by_raise_fault(pname),
        findings,
    )
    # SEC-007: RaiseFault attached inside faultRules or defaultFaultRule
    if ptype == "RaiseFault" and pname in fault_rule_policies:
      findings.append(
          Finding(
              "SEC-007",
              "error",
              rel_feat,
              f"RaiseFault policy '{pname}' is referenced inside faultRules/defaultFaultRule; use AssignMessage instead.",
          )
      )
    # SEC-010: Quota/LLMTokenQuota referencing verifyapikey.* when proxy uses OAuthV2 VerifyAccessToken without VerifyAPIKey
    if ptype in ("Quota", "LLMTokenQuota") and has_oauth_verify_token and not has_verify_api_key:
      if "verifyapikey." in json.dumps(pol.get("content", {})):
        findings.append(
            Finding(
                "SEC-010",
                "warning",
                rel_feat,
                f"Policy '{pname}' ({ptype}) references 'verifyapikey.*' variables, but this proxy uses OAuthV2 VerifyAccessToken without VerifyAPIKey; use unprefixed 'apiproduct.developer.*' variables instead.",
            )
        )

  # SEC-009: In MCP proxyOperationMode, VerifyAPIKey must run after ParsePayload (single-flow and cross-feature PreFlow)
  pom = _as_dict(tmpl.get("proxyOperationMode"))
  if str(pom.get("value", "")).strip().upper() == "MCP":
    sec009_reported = False
    for seq_path, step_names in all_request_sequences:
      types_in_order = [
          str(defined_policies[s][0].get("type", "")) if s in defined_policies else ""
          for s in step_names
      ]
      if "VerifyAPIKey" in types_in_order and "ParsePayload" in types_in_order:
        if types_in_order.index("VerifyAPIKey") < types_in_order.index("ParsePayload"):
          if not sec009_reported:
            findings.append(
                Finding(
                    "SEC-009",
                    "error",
                    seq_path,
                    "MCP proxy attaches VerifyAPIKey before ParsePayload; run ParsePayload first so API Product payloadOperationGroup tool authorization can inspect the parsed MCP operation.",
                )
            )
            sec009_reported = True

  return findings


def lint_xml_bundle(
    bundle_dir: Path, repo_root: Path, skip_ex001: bool = False
) -> list[Finding]:
  findings: list[Finding] = []
  rel_bundle = _rel(bundle_dir, repo_root)
  is_sharedflow = bundle_dir.name == "sharedflowbundle"

  defined_policies: dict[str, Path] = {}
  policy_types: dict[str, str] = {}
  fail_open_auth_policies: list[tuple[str, str, str]] = []
  policies_dir = bundle_dir / "policies"
  if policies_dir.is_dir():
    for xml_file in sorted(policies_dir.glob("*.xml")):
      try:
        tree = ET.parse(xml_file)
        root = tree.getroot()
        pname = root.attrib.get("name") or xml_file.stem
        rel_pol = _rel(xml_file, repo_root)
        defined_policies[pname] = xml_file
        policy_types[pname] = root.tag
        _scan_secrets_in_text(xml_file.read_text(encoding="utf-8"), rel_pol, findings)
        if root.tag in AUTH_POLICY_TYPES and _is_true(root.attrib.get("continueOnError")):
          fail_open_auth_policies.append((pname, root.tag, rel_pol))
        if root.tag == "CORS":
          origins = (root.findtext("AllowOrigins") or "").strip()
          creds = (root.findtext("AllowCredentials") or "").strip().lower() == "true"
          if origins == "*" and creds:
            findings.append(
                Finding("SEC-005", "error", rel_pol, f"CORS policy '{pname}' combines AllowOrigins='*' with AllowCredentials=true.")
            )
        if root.tag == "Javascript":
          tl = root.attrib.get("timeLimit")
          if tl and tl.isdigit() and int(tl) > 200:
            findings.append(
                Finding("PERF-001", "warning", rel_pol, f"Javascript policy '{pname}' sets timeLimit={tl}ms (> 200ms).")
            )
      except ET.ParseError as exc:
        findings.append(
            Finding("XML-001", "error", _rel(xml_file, repo_root), f"Invalid XML: {exc}")
        )

  referenced_policies: set[str] = set()
  fault_rule_policies: set[str] = set()
  xml_request_sequences: list[list[str]] = []
  target_names: set[str] = set()

  def _collect_xml_flows_and_faults(root_el: ET.Element) -> None:
    for flow_container in (
        root_el.findall("./PreFlow/Request")
        + root_el.findall("./PostFlow/Request")
        + root_el.findall("./Flows/Flow/Request")
        + ([root_el] if is_sharedflow else [])
    ):
      seq = [
          el.text.strip()
          for el in flow_container.findall("./Step/Name")
          if el.text and el.text.strip()
      ]
      if seq:
        xml_request_sequences.append(seq)
    for fr_container in root_el.findall("./FaultRules/FaultRule") + root_el.findall("./DefaultFaultRule"):
      for name_el in fr_container.findall(".//Step/Name"):
        if name_el.text and name_el.text.strip():
          fault_rule_policies.add(name_el.text.strip())

  targets_dir = bundle_dir / "targets"
  if targets_dir.is_dir():
    for txml in sorted(targets_dir.glob("*.xml")):
      rel_tgt = _rel(txml, repo_root)
      try:
        root = ET.parse(txml).getroot()
        target_names.add(root.attrib.get("name") or txml.stem)
        _collect_xml_flows_and_faults(root)
        for name_el in root.findall(".//Step/Name"):
          if name_el.text:
            referenced_policies.add(name_el.text.strip())
        # SEC-008: SSLInfo/IgnoreValidationErrors=true on target XML
        ignore_val = root.findtext(".//HTTPTargetConnection/SSLInfo/IgnoreValidationErrors")
        if ignore_val is not None and _is_true(ignore_val):
          findings.append(
              Finding(
                  "SEC-008",
                  "error",
                  rel_tgt,
                  "TargetEndpoint sets HTTPTargetConnection/SSLInfo/IgnoreValidationErrors=true, disabling TLS certificate validation.",
              )
          )
      except ET.ParseError as exc:
        findings.append(
            Finding("XML-001", "error", rel_tgt, f"Invalid target XML: {exc}")
        )

  endpoints_dir = bundle_dir / ("sharedflows" if is_sharedflow else "proxies")
  if endpoints_dir.is_dir():
    for exml in sorted(endpoints_dir.glob("*.xml")):
      rel_ep = _rel(exml, repo_root)
      try:
        root = ET.parse(exml).getroot()
        _collect_xml_flows_and_faults(root)
        for name_el in root.findall(".//Step/Name"):
          if name_el.text:
            referenced_policies.add(name_el.text.strip())
        if not is_sharedflow:
          bp = root.findtext(".//HTTPProxyConnection/BasePath")
          if bp and not skip_ex001 and not EX001_REGEX.search(bp.strip()):
            findings.append(
                Finding("EX-001", "error", rel_ep, f"BasePath '{bp.strip()}' does not match '/v<N>/samples/' convention.")
            )
          for rr in root.findall(".//RouteRule"):
            tgt_el = rr.find("TargetEndpoint")
            if tgt_el is not None and tgt_el.text:
              tname = tgt_el.text.strip()
              if tname not in target_names:
                findings.append(
                    Finding("PD001", "error", rel_ep, f"RouteRule references undefined TargetEndpoint '{tname}'.")
                )
      except ET.ParseError as exc:
        findings.append(Finding("XML-001", "error", rel_ep, f"Invalid endpoint XML: {exc}"))

  # SEC-003 parity for XML bundles
  for pname, ptype, rel_pol in fail_open_auth_policies:
    followed = any(
        any(policy_types.get(later) == "RaiseFault" for later in seq[idx + 1 :])
        for seq in xml_request_sequences
        for idx, s in enumerate(seq)
        if s == pname
    )
    findings.append(
        Finding(
            "SEC-003",
            "warning" if followed else "error",
            rel_pol,
            f"Auth policy '{pname}' ({ptype}) sets continueOnError='true'; ensure fail-closed RaiseFault enforcement immediately follows.",
        )
    )

  # SEC-007 parity for XML bundles
  for pname in sorted(fault_rule_policies):
    if policy_types.get(pname) == "RaiseFault":
      rel_pol = _rel(defined_policies[pname], repo_root) if pname in defined_policies else rel_bundle
      findings.append(
          Finding(
              "SEC-007",
              "error",
              rel_pol,
              f"RaiseFault policy '{pname}' is referenced inside FaultRules/DefaultFaultRule; use AssignMessage instead.",
          )
      )

  for ref in sorted(referenced_policies):
    if ref not in defined_policies:
      findings.append(Finding("BN010", "error", rel_bundle, f"Step references undefined policy '{ref}'."))

  for pname, ppath in sorted(defined_policies.items()):
    if pname not in referenced_policies:
      findings.append(
          Finding("BN005", "warning", _rel(ppath, repo_root), f"Policy '{pname}' is never attached.")
      )

  jsc_dir = bundle_dir / "resources" / "jsc"
  if jsc_dir.is_dir():
    for js_file in sorted(jsc_dir.glob("*.js")):
      _check_js_content(js_file.read_text(encoding="utf-8", errors="ignore"), _rel(js_file, repo_root), findings)

  return findings


def discover_targets(root_path: Path, include_xml: bool = False) -> tuple[list[Path], list[Path]]:
  if root_path.is_file() and root_path.name == "template.yaml":
    return [root_path], []

  templates: list[Path] = []
  xml_bundles: list[Path] = []
  for dirpath, dirnames, filenames in os.walk(root_path):
    dirnames[:] = sorted(
        d for d in dirnames if d not in {".git", "node_modules", ".venv", "__pycache__", "target"}
    )
    current = Path(dirpath)
    if "template.yaml" in filenames:
      templates.append(current / "template.yaml")
    if include_xml and current.name in {"apiproxy", "sharedflowbundle"}:
      xml_bundles.append(current)
  return templates, xml_bundles


def main(argv: list[str] | None = None) -> int:
  parser = argparse.ArgumentParser(
      description="Zero-Node deterministic linter for Apigee Feature Templates (AFT YAML) and XML bundles."
  )
  parser.add_argument(
      "paths",
      nargs="*",
      default=["."],
      help="Paths to template.yaml files or sample directories to lint (default: current directory).",
  )
  parser.add_argument(
      "--include-xml",
      action="store_true",
      help="Also lint legacy XML apiproxy/ and sharedflowbundle/ directories.",
  )
  parser.add_argument(
      "--skip-ex001",
      action="store_true",
      help="Skip apigee-samples /v<N>/samples/ basePath check (use for external customer repositories).",
  )
  parser.add_argument(
      "--strict",
      action="store_true",
      help="Exit non-zero on warnings in addition to errors.",
  )
  parser.add_argument(
      "--format",
      choices=("text", "json"),
      default="text",
      help="Output format (default: text).",
  )
  args = parser.parse_args(argv)

  repo_root = Path.cwd().resolve()
  all_findings: list[Finding] = []
  templates_checked = 0
  xml_checked = 0

  for p_str in args.paths:
    target = Path(p_str).resolve()
    if not target.exists():
      print(f"ERROR: path does not exist: {p_str}", file=sys.stderr)
      return 2
    templates, xml_bundles = discover_targets(target, include_xml=args.include_xml)
    for tmpl in templates:
      templates_checked += 1
      all_findings.extend(lint_aft_template(tmpl, repo_root, skip_ex001=args.skip_ex001))
    for bundle in xml_bundles:
      xml_checked += 1
      all_findings.extend(lint_xml_bundle(bundle, repo_root, skip_ex001=args.skip_ex001))

  errors = [f for f in all_findings if f.severity == "error"]
  warnings = [f for f in all_findings if f.severity == "warning"]

  if args.format == "json":
    payload = {
        "templates_checked": templates_checked,
        "xml_bundles_checked": xml_checked,
        "error_count": len(errors),
        "warning_count": len(warnings),
        "findings": [f.to_dict() for f in all_findings],
    }
    print(json.dumps(payload, indent=2))
  else:
    for f in all_findings:
      print(f"[{f.severity.upper()}] {f.rule_id} {f.path}: {f.message}")
    print(
        f"Checked {templates_checked} AFT template(s)"
        + (f" and {xml_checked} XML bundle(s)" if args.include_xml else "")
        + f": {len(errors)} error(s), {len(warnings)} warning(s)."
    )

  if errors or (args.strict and warnings):
    return 1
  return 0


if __name__ == "__main__":
  sys.exit(main())
