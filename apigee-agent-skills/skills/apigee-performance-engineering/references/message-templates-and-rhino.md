<!-- cspell:ignore propertyset xeger -->
# MessageTemplate Chaining and High-Performance Rhino JS

## 1. Replacing JavaScript with `AssignMessage` + `MessageTemplate`

Before writing a JavaScript policy, check whether chained `<AssignVariable>` blocks with Apigee's built-in `MessageTemplate` functions can execute natively:

- **String & formatting:** `toLowerCase`, `toUpperCase`, `substring`, `replaceAll`, `replaceFirst`, `trim`, `xeger`
- **Encoding & escaping:** `encodeBase64`, `decodeBase64`, `encodeURI`, `escapeJSON`, `escapeXML`, `escapeXML11`
- **Extraction & parsing:** `jsonPath`, `xpath`, `firstnonnull`
- **Hashing & crypto:** `sha256Hex`, `sha256Base64`, `sha512Hex`, `sha512Base64`, `hmacSha256Hex`, `hmacSha256Base64`, `createUuid`
- **Time formatting:** `timeFormat`, `timeFormatUTCMs`, `timeFormatUTC`

**`substring()` gotcha:** Pass exact character offsets (`{substring(var,0,8)}`) and verify non-empty inputs before slicing so out-of-range offsets do not produce unexpected empty strings or unresolved template outputs.

**`jsonPath()` & `firstnonnull()` gotchas:** Never place spaces after commas inside `jsonPath('$.path',request.content,true)` (Apigee treats leading whitespace as part of the variable name and silently returns empty string; enforced by `SEC-006`). Never nest `jsonPath(...)` directly inside `firstnonnull(...)` because `firstnonnull` splits arguments on every inner comma (`AFT-008`); extract `jsonPath(...)` into an intermediate `AssignVariable` first, then apply `firstnonnull(...)` in the next `AssignVariable`.

## 2. Six Rules for High-Performance Rhino JavaScript

1. **Wrap every script in `'use strict'` IIFE:** `(function() { 'use strict'; ... })();` prevents accidental global properties from persisting across pooled Rhino scopes.
2. **Cache `context.getVariable()` reads locally:** Each `context.getVariable()` crosses the JS-to-Java bridge. Read each flow variable once into a local `var`, compute locally, and write back minimal output variables.
3. **Never touch `.content.asJSON` or `.content.asXML`:** Always read `var raw = context.getVariable('request.content')` once and use `JSON.parse(raw)` inside `try/catch`.
4. **Use PropertySets instead of large `<Properties>` blocks:** Externalize static lookup config into `{propertyset.<set>.<key>}` instead of repeating per-policy XML properties.
5. **Avoid heavy CPU loops and large regex backtracking:** Keep `<Javascript timeLimit="200">` (<= 200 ms); offload complex CPU transforms to Cloud Run via `ExternalCallout` or `ServiceCallout`.
6. **Never block on `httpClient` + `exchange.waitForComplete()`:** Use native `ServiceCallout` or `ExternalCallout` for outbound calls so Message Processor threads are not pinned waiting on network I/O.
