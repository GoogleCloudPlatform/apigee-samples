# Property Set

This sample shows how to define a [Property Set](https://cloud.google.com/apigee/docs/api-platform/cache/property-sets) resource and read its values in an Apigee proxy, authored as an Apigee Feature Template and deployed with `gcloud`:

* [AssignMessage](https://cloud.google.com/apigee/docs/api-platform/reference/policies/assign-message-policy) builds a clean loopback JSON response (`createNew="true"`) using `{escapeJSON(propertyset.myProps.*)}`.
* [JavaScript](https://cloud.google.com/apigee/docs/api-platform/reference/policies/javascript-policy) reads additional values from the same property set via `context.getVariable('propertyset.myProps.*')` and writes them to HTTP response headers (`x-baz` and `x-note`).

## About Property Sets

A property set is a custom collection of key/value pairs stored in a `.properties` resource file. Property sets are intended for non-sensitive configuration that should not be hard-coded in policies. Store secrets and credentials in encrypted Key Value Maps (KVMs), not in property sets.

Access property set values anywhere flow variables are supported using:

```text
propertyset.<property_set_name>.<property_name>
```

## Implementation on Apigee

This sample is configured as a loopback (no-target) API proxy with an embedded `myProps.properties` resource:

```properties
# myProps.properties file
foo=bar
baz=biff
message=This is a basic message.
note_message=This is an important message.
error_message=This is an error message.
```

In the response `PreFlow`:

1. `AM-SetResponseUsingPropertySet` creates a fresh HTTP `200 OK` JSON response (`createNew="true"`, preventing inbound request headers from reflecting back to clients) containing `foo` and `message`.
2. `JS-SetHeadersUsingPropertySet` reads `baz` and `note_message` from `myProps` and sets the `x-baz` and `x-note` response headers.

## Screencast

[![Environment Configuration with Property Sets video walkthrough](https://img.youtube.com/vi/4qo_9V_eO30/0.jpg)](https://www.youtube.com/watch?v=4qo_9V_eO30)

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Configure [external access](https://cloud.google.com/apigee/docs/api-platform/get-started/configure-routing#external-access) for API traffic to your Apigee X instance
3. Access to import and deploy API proxies in Apigee
4. Make sure the following tools are available in your terminal's `$PATH` (Cloud Shell has these preconfigured):
   * [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
   * `curl`
   * `jq`

## Quickstart with Cloud Shell
Launch the interactive Cloud Shell tutorial to walk through this sample step by step:
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=property-set/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to the `property-set` directory:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/property-set
```

2. Edit `env.sh` and configure the following variables:

* `PROJECT`: the project where your Apigee organization is located
* `APIGEE_HOST`: the externally reachable hostname of the Apigee environment group that contains `APIGEE_ENV`
* `APIGEE_ENV`: the Apigee environment where the demo proxy should be deployed

Source `env.sh`:

```bash
source ./env.sh
```

3. Deploy the Apigee API proxy and run the smoke tests:

```bash
./deploy.sh
```

## Example Requests

You can re-run the automated smoke tests at any time:

```bash
./test/smoke.sh
```

Or test the proxy directly with `curl`:

```bash
curl -i "https://$APIGEE_HOST/v1/samples/property-set"
```

Expected JSON response body:

```json
{
  "foo": "bar",
  "message": "This is a basic message."
}
```

With response headers `x-baz: biff` and `x-note: This is an important message.`.

## Cleanup

To undeploy and delete the `property-set` API proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up.sh
```
