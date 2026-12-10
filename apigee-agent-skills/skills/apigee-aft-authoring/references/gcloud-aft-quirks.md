<!-- cspell:ignore aftlint defaultEndpoint mktemp postClientFlow -->
# `gcloud` AFT Compiler Quirks and Workarounds

Keep these verified `gcloud apigee apis import --from-template` behaviors in mind when debugging or authoring AFT YAML:

1. **Opaque parse errors:** `gcloud apigee apis import` collapses YAML and schema exceptions into a generic `"Failed to parse template/feature file"` message. Always re-run with `--verbosity=debug` (and run `aft_lint.py` offline first) to see the exact field or line causing the failure.
2. **No `--parameters` or `--set` flag:** `gcloud` imports parameter `default:` values as written in YAML. To inject environment-specific values (such as target Cloud Run URLs or hostnames) at deploy time, copy `template.yaml` and `features/` into a `mktemp -d` directory and rewrite only the targeted `default:` lines with `awk`, removing the staging directory on `EXIT`.
3. **Feature `uid` parameter scoping:** If a feature defines `uid: myfeat` and parameter `TargetUrl`, parameter overrides may need the `uid`-prefixed name (`myfeat.TargetUrl`). Keep parameter names explicit and avoid redundant `uid` overrides on single-feature proxies.
4. **Equal priority collisions:** Two features attached to the same template with the same integer `priority` fail compilation (`EqualPriorityConflict`). Assign distinct priorities only when multi-feature ordering is truly required.
5. **`defaultEndpoint` drops `postClientFlow`:** Define an explicit `endpoints:` array (`name: default`, `basePath: ...`, `routes: ...`, `postClientFlow: ...`) whenever `PostClientFlow` logging is needed.
6. **Target connection syntax:** Use `url:` for simple HTTPS targets or `httpTargetConnection:` when configuring `SSLInfo` (`Enabled: true`, `Enforce: true`), `Authentication` (`GoogleIDToken` / `GoogleAccessToken`), or `Properties` (`connect.timeout.millis`, `io.timeout.millis`, `request.streaming.enabled`).
7. **Deployment readiness:** `gcloud apigee apis deploy` returns before runtime routing finishes warming up. Always poll `gcloud apigee deployments describe "$REV" --format="value(state)"` until `READY` before running smoke tests.
