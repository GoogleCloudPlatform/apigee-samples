# CEL Evaluator Java Callout

This sample deploys an Apigee API proxy that uses a custom [Java Callout](https://cloud.google.com/apigee/docs/api-platform/reference/policies/java-callout-policy) to evaluate [Common Expression Language (CEL)](https://github.com/google/cel-spec) expressions.

## About

The CEL Evaluator Java callout lets an API proxy run expression-based logic without invoking an external service. CEL is strongly typed, fast, and side-effect free, which makes it well suited for request validation, authorization checks, routing conditions, and value checks.

## Purpose

This sample demonstrates how to:

- Bind Apigee flow variables (including aliases such as `user_agent:request.header.User-Agent`) to CEL variables.
- Resolve Apigee message templates (such as `Hello {sample.name}`) and pass the result to a CEL expression.
- Parse policy configuration and compile static CEL expressions once at initialization, while caching dynamic expressions in a bounded thread-safe cache.
- Package a multi-JAR Java callout with Maven and deploy it to Apigee X or hybrid with default JVM permissions.

## Components

- `callout/`: Maven project containing `CelEvaluator` and JUnit unit tests.
- `apiproxy/policies/AM-Set-Variables.xml`: Sets `sample.name` from `request.queryparam.name` with a default value of `World`.
- `apiproxy/policies/JC-Evaluate-CEL.xml`: Executes `com.google.apigee.callouts.CelEvaluator` and stores the result in `cel_result`.
- `apiproxy/policies/AM-Return-Response.xml`: Returns a JSON-escaped response with defensive HTTP headers (`Cache-Control`, `X-Content-Type-Options`, `X-Frame-Options`, `Content-Security-Policy`).
- `apiproxy/policies/AM-Handle-Fault.xml`: `DefaultFaultRule` response handler that returns a sanitized `application/problem+json` error without leaking internal diagnostics.
- `test/smoke.sh`: End-to-end smoke test script using `curl` and `jq`.

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro).
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance.
3. A Linux-based shell with the following tools on `$PATH`:
   - [gcloud CLI](https://cloud.google.com/sdk/docs/install)
   - `curl`
   - `jq`
   - `java` (11 or later)
   - `mvn` (3.9.0 or later)

## QuickStart (Cloud Shell)

Use the Cloud Shell tutorial to deploy and test this sample:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=cel-evaluator/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repository and switch to the `cel-evaluator` directory:

   ```bash
   git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
   cd apigee-samples/cel-evaluator
   ```

2. Edit `env.sh` and set your environment variables:

   - `PROJECT`: Google Cloud project ID hosting your Apigee organization.
   - `APIGEE_ENV`: Apigee environment name.
   - `APIGEE_HOST`: Externally reachable hostname for your Apigee environment group.

   Source the environment file:

   ```bash
   source ./env.sh
   ```

3. Build and deploy the sample:

   ```bash
   ./deploy-cel-evaluator.sh
   ```

   This script downloads the Apigee Java callout dependencies, runs Maven unit tests, copies runtime JARs into `apiproxy/resources/java/`, deploys the proxy with `apigeecli`, and runs `./test/smoke.sh`.

## Testing

Run the automated smoke test suite:

```bash
./test/smoke.sh
```

Or send a manual request:

```bash
curl -s "https://$APIGEE_HOST/v1/samples/cel-evaluator-example?name=ApigeeUser" | jq .
```

Expected response:

```json
{
  "success": true,
  "cel_result": true,
  "greeting": "Hello ApigeeUser",
  "user_agent_from_cel": "curl/8.5.0"
}
```

Sending a request with an empty `User-Agent` header returns `"cel_result": false`:

```bash
curl -s -H "User-Agent:" "https://$APIGEE_HOST/v1/samples/cel-evaluator-example?name=ApigeeUser" | jq .
```

## Configuration Reference

The Java callout policy is configured in `apiproxy/policies/JC-Evaluate-CEL.xml`:

```xml
<JavaCallout name="JC-Evaluate-CEL">
  <DisplayName>JC-Evaluate-CEL</DisplayName>
  <ClassName>com.google.apigee.callouts.CelEvaluator</ClassName>
  <Properties>
    <Property name="input-variables">user_agent:request.header.User-Agent</Property>
    <Property name="input-templates">greeting:Hello {sample.name}</Property>
    <Property name="expression">size(user_agent) &gt; 0 &amp;&amp; greeting.startsWith("Hello")</Property>
    <Property name="output-variable">cel_result</Property>
  </Properties>
  <ResourceURL>java://cel-evaluator.jar</ResourceURL>
</JavaCallout>
```

Apigee loads all JAR files placed under `apiproxy/resources/java/` automatically at runtime. To include a literal comma inside an `input-templates` entry, escape it as `\,`.

## Security and Performance Notes

- **Expression source trust**: Never bind untrusted client input (headers, query parameters, or payloads) to the `expression` property. Load dynamic expressions only from trusted configuration such as PropertySets, KVMs, or API Product attributes.
- **Resource bounds**: `CelEvaluator` enforces expression length (4096 characters), parse recursion depth (64), comprehension iteration limits (1000), and a bounded dynamic program cache (1000 entries).
- **Diagnostic isolation**: On error, `CelEvaluator` writes only a safe category code to `cel_error_code` (`CEL_COMPILATION_ERROR`, `CEL_EVALUATION_ERROR`, `CEL_CONFIGURATION_ERROR`, or `CEL_EXECUTION_ERROR`) and writes raw exception details to `private.cel_error` and `private.cel_stacktrace` so they are masked in Debug sessions.
- **Error handling**: `CelEvaluator` attaches the underlying exception cause to `ExecutionResult` so `<JavaCallout continueOnError="true">` behaves as expected, and `default.xml` enforces `AM-Handle-Fault` via `DefaultFaultRule` to avoid leaking internal fault payloads.

## Cleanup

To undeploy and delete the proxy and remove local build artifacts:

```bash
source ./env.sh
./clean-up-cel-evaluator.sh
```
