<!-- cspell:ignore apihub llms postClientFlow -->
# Operations & Analytics Lens

Functional references for structured Google Cloud Logging in `PostClientFlow`, streaming SSE logging, shadow traffic mirroring, load balancer exposure, and operational verification.

Agent index for this lens: [`llms-operations-analytics.txt`](../llms-operations-analytics.txt)

## Operational Best Practices

- **Asynchronous logging:** Place `MessageLogging` policies in `PostClientFlow` so logging does not add latency to the client response path. When using AFT YAML, define an explicit `endpoints:` list rather than `defaultEndpoint` so `postClientFlow` is preserved by `gcloud`.
- **Direct Console Trace links:** Modern sample deploy scripts print direct Cloud Console URLs for Apigee Debug (`/debug?project=<PROJECT>`) and Develop (`/develop/<REV>`) so operators can inspect live policy execution immediately.
- **Zero-impact canary testing:** Use the `traffic-mirroring-sharedflow` pattern to shadow production traffic to candidate backends asynchronously without delaying primary responses.

## Active Samples

<!-- BEGIN GENERATED CATALOG: operations-analytics -->
<!-- END GENERATED CATALOG: operations-analytics -->
