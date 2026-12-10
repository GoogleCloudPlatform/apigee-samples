<!-- cspell:ignore llmopgrp opgrp -->
# `apigeecli` Control-Plane CRUD Reference and Quirks

Pass `--disable-check` on automated `apigeecli` calls so interactive version checks never pollute JSON stdout piped into `jq`.

## Verified Edge Cases

1. **`apigeecli apps get --name <app>` return shape:** Returns a JSON **array** when found (`[{...}]`) and an error or `{}` when missing. Check existence with:
   ```bash
   jq -e --arg a "$APP_NAME" 'type == "array" and any(.[]; .name == $a)'
   ```
2. **Deleting apps requires `developerId`:** Retrieve `developerId` via `apigeecli developers get --email "$DEV_EMAIL" ... | jq -r '.developerId'` before calling `apigeecli apps delete --id "$DEVELOPER_ID" --name "$APP_NAME"`.
3. **KVM entry updates with `/` in keys:** `apigeecli kvms entries update` returns HTTP `404` if a KVM key contains `/`. Compare existing entries via `apigeecli kvms entries list` first and skip unchanged keys (or delete and recreate the entry).
4. **Checking environment resources (`res list` vs. `res get`):** `apigeecli res get` downloads the file into the current working directory. Always check resource existence via `apigeecli res list` piped to `jq`.
5. **Scoped API Products:** Pass `--scopes` once per scope (for example, `--scopes "read" --scopes "write"`) alongside `--opgrp` (or `--llmopgrp` for LLM token quotas).
6. **Shared Flows canary promotion:** Maintain Shared Flows in a dedicated platform repository with code-owner gates and deploy with `apigeecli sharedflows create bundle ... --ovr --wait`.
