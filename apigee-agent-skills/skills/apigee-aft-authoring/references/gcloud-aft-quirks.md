<!-- cspell:ignore aftlint basepath defaultEndpoint errorevents flowcallout keepalive mktemp pathsuffix postClientFlow sharedflowbundle -->
# `gcloud` AFT Compiler Quirks and XML-to-AFT Reference

Keep these verified `gcloud apigee apis import --from-template` behaviors in mind when authoring or migrating AFT YAML proxies:

## 1. Compiler Quirks and Workarounds

1. **Opaque parse errors:** `gcloud apigee apis import` collapses YAML and schema exceptions into a generic `"Failed to parse template/feature file"` message. Always re-run with `--verbosity=debug` (and run `aft_lint.py` offline first) to see the exact field or line causing the failure.
2. **No `--parameters` or `--set` flag:** `gcloud` imports parameter `default:` values as written in YAML. To inject environment-specific values (such as target Cloud Run URLs or hostnames) at deploy time, copy `template.yaml` and `features/` into a `mktemp -d` directory and rewrite only the targeted `default:` lines with `awk`, removing the staging directory on `EXIT`.
3. **Feature `uid` parameter scoping:** If a feature defines `uid: my_feature` and parameter `TargetUrl`, parameter overrides may need the `uid`-prefixed name (`my_feature.TargetUrl`). Keep parameter names explicit and avoid redundant `uid` overrides on single-feature proxies.
4. **Equal priority collisions:** Two features attached to the same template with the same integer `priority` fail compilation (`EqualPriorityConflict`). Assign distinct priorities only when multi-feature ordering is truly required.
5. **`defaultEndpoint` drops `postClientFlow`:** Define an explicit `endpoints:` array (`name: default`, `basePath: ...`, `routes: ...`, `postClientFlow: ...`) whenever `PostClientFlow` logging is needed.
6. **Target connection syntax:** Use `url:` for simple HTTPS targets or `httpTargetConnection:` when configuring `SSLInfo` (`Enabled: 'true'`, `Enforce: 'true'`, `IgnoreValidationErrors: 'false'`), `Authentication` (`GoogleIDToken` / `GoogleAccessToken`), or `Properties` (`connect.timeout.millis`, `io.timeout.millis`, `request.streaming.enabled`).
7. **Deployment readiness:** `gcloud apigee apis deploy` returns before runtime routing finishes warming up. Always poll `gcloud apigee deployments describe "$REV" --format="value(state)"` until `READY` (aborting on `ERROR` or `FAILED`) before running tests.
8. **Duplicate flow names across `Request` and `Response` (`AFT-001`):** Defining two entries in `flows:` with the same `name` (for example, `PreFlow` `mode: Request` and `PreFlow` `mode: Response`, or two conditional flows with the same `name`) causes `gcloud` AFT to emit duplicate XML elements instead of merging `<Request>` and `<Response>`. Apigee then ignores one direction, which can silently bypass Request security policies. Put request steps in `PreFlow` (`mode: Request`) and response steps in `PostFlow` (`mode: Response`).
9. **Nested `jsonPath()` inside `firstnonnull()` and comma whitespace (`AFT-008`, `SEC-006`):** Apigee `AssignMessage` `Template` expressions split `firstnonnull(...)` arguments on every comma, breaking `{firstnonnull(jsonPath('$.model',request.content,true),'default')}`. Extract the JSONPath into an intermediate `AssignVariable` first, then apply `firstnonnull(...)` in the next `AssignVariable`. Never put spaces after commas inside `jsonPath('$.x',request.content,true)` because leading spaces become part of the variable name and silently return empty string.
10. **LLM `ProxyOperationMode` `defaultFormat` attribute:** Apigee X uses `<ProxyOperationMode defaultFormat="OPENAI_CHAT_COMPLETIONS">LLM</ProxyOperationMode>` to format request-path faults when no backend target route runs yet, while older `gcloud` AFT releases still serialize `defaultLlmProvider` (which the server ignores). Verify or patch the imported revision descriptor if request-path faults must return provider-native envelopes.
11. **`EventFlow` `<KeepAlive>` and `<ErrorEvent>`:** `gcloud apigee apis import --from-template` currently serializes `<EventFlow content-type="text/event-stream"><Response><Step>...</Step></Response></EventFlow>` without `<KeepAlive>` or `<ErrorEvent>` children. When an SSE proxy requires stream heartbeats or custom upstream-failure error frames, inspect the imported revision ZIP (`apiproxy/targets/default.xml`) and patch `<KeepAlive interval="15">` / `<ErrorEvent>` before deploying.
12. **Unquoted YAML regex escaping in `condition:`:** Unquoted YAML scalars treat backslashes literally. Write `proxy.pathsuffix ~~ "(?i).*(\.\.|%2e|%2f).*"` with single backslashes in unquoted `condition:` lines (or double backslashes only inside double-quoted YAML strings); double-escaping in an unquoted scalar silently matches literal backslash characters instead of dots or whitespace.

## 2. XML-to-AFT YAML Translation Reference

Use these verified mappings when migrating legacy XML `apiproxy/` bundles to AFT YAML:

- **XML attributes -> `metadata:` mapping:** `<VerifyAPIKey async="false" continueOnError="false" enabled="true" name="VA-Key">` becomes `VerifyAPIKey.metadata: { async: 'false', continueOnError: 'false', enabled: 'true', name: VA-Key }`. Always quote booleans (`'true'`/`'false'`) and keep `policy.name` identical to `metadata.name`.
- **Element text + attributes -> `_text:` alongside `metadata:`:** `<Header name="X-Content-Type-Options">nosniff</Header>` becomes `{ metadata: { name: X-Content-Type-Options }, _text: nosniff }`.
- **Repeated sibling elements -> YAML list:** Multiple `<Header>`, `<AssignVariable>`, `<Property>`, or `<Variable>` elements become a YAML sequence under the element key.

### Verified `FlowCallout` Policy in AFT YAML

```yaml
policies:
  - name: FC-OrgSecurityBaseline
    type: FlowCallout
    content:
      FlowCallout:
        metadata:
          async: 'false'
          continueOnError: 'false'
          enabled: 'true'
          name: FC-OrgSecurityBaseline
        DisplayName: FC-OrgSecurityBaseline
        SharedFlowBundle: org-security-baseline
```

### Verified Real-Target `httpTargetConnection` with TLS, Timeouts, and Fault Handling

```yaml
defaultTarget:
  httpTargetConnection:
    URL: '{TargetUrl}'
    SSLInfo:
      Enabled: 'true'
      Enforce: 'true'
      IgnoreValidationErrors: 'false'
    Properties:
      Property:
        - metadata:
            name: connect.timeout.millis
          _text: '5000'
        - metadata:
            name: io.timeout.millis
          _text: '30000'
  flows:
    - name: PreFlow
      mode: Request
      steps:
        - name: AM-PrepareTargetRequest
  defaultFaultRule:
    name: target-default-fault-rule
    alwaysEnforce: true
    steps:
      - name: AM-HandleFault
        condition: sanitized_error_applied != "true"
```

Inside `AM-PrepareTargetRequest`, set `AssignVariable: { Name: target.copy.pathsuffix, Value: 'false' }` when routing to a fixed upstream endpoint, and strip client auth headers (`x-apikey`, `Authorization`) before forwarding.

### Attaching an Org-Wide Shared Flow to a Flow Hook

Shared Flows remain XML (`sharedflowbundle/`) deployed via `apigeecli sharedflows create` / `deploy`. Attach or detach environment Flow Hooks (`PreProxyFlowHook`, `PreTargetFlowHook`, `PostTargetFlowHook`, `PostProxyFlowHook`) via Apigee Management REST:

```bash
# Attach Shared Flow to PreProxyFlowHook (verify existing attachment first in shared envs)
curl -fsS -X PUT \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"sharedFlow":"org-security-baseline","continueOnError":false}' \
  "https://apigee.googleapis.com/v1/organizations/${PROJECT}/environments/${APIGEE_ENV}/flowhooks/PreProxyFlowHook"
```
