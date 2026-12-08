# Apigee CEL Evaluator Tutorial

---

This sample configures an Apigee API proxy with a CEL Evaluator Java Callout policy.

---

## Setup environment

Ensure you have an active Google Cloud account selected in Cloud Shell:

```sh
gcloud auth login
```

Navigate to the `cel-evaluator` directory:

```sh
cd cel-evaluator
```

Edit `env.sh` and set your environment variables:

- `PROJECT`: Google Cloud project ID hosting your Apigee organization.
- `APIGEE_ENV`: Apigee environment name.
- `APIGEE_HOST`: Externally reachable hostname for the Apigee environment group containing `APIGEE_ENV`.

Click <walkthrough-editor-open-file filePath="cel-evaluator/env.sh">here</walkthrough-editor-open-file> to open `env.sh` in the editor.

Source `env.sh`:

```sh
source ./env.sh
```

## Deploy Apigee components

Build the Java callout, deploy the proxy, and run the smoke tests:

```sh
./deploy-cel-evaluator.sh
```

## Test the API

Run the smoke test suite at any time:

```sh
./test/smoke.sh
```

Or send a sample request directly:

```sh
curl -s "https://$APIGEE_HOST/v1/samples/cel-evaluator-example?name=ApigeeUser" | jq .
```

> _You can also inspect the policy execution in the Apigee [Debug](https://cloud.google.com/apigee/docs/api-platform/debug/trace) view._

A successful response returns `"cel_result": true` along with the resolved greeting.

## Conclusion

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have deployed and tested an Apigee API proxy that evaluates CEL expressions using a custom Java callout.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

To remove the deployed proxy and local build artifacts:

```bash
source ./env.sh
./clean-up-cel-evaluator.sh
```
