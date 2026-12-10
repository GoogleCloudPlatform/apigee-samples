# Extract Variables and Assign Message

This sample shows how to extract fields from XML and JSON responses using Apigee policies, authored as an Apigee Feature Template and deployed with `gcloud`:

* [ExtractVariables](https://cloud.google.com/apigee/docs/api-platform/reference/policies/extract-variables-policy) to extract XML fields via XPath and JSON fields via JSONPath.
* [XMLToJSON](https://cloud.google.com/apigee/docs/api-platform/reference/policies/xml-json-policy) to convert the XML response from the target server into JSON.
* [AssignMessage](https://cloud.google.com/apigee/docs/api-platform/reference/policies/assign-message-policy) to expose the extracted values as HTTP response headers (`mock.city`, `mock.state`, `mock.firstName`, `mock.lastName`).

## Implementation on Apigee

This sample uses the Apigee Mock Target API (`https://mocktarget.apigee.net/xml`), which returns:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<root><city>San Jose</city><firstName>John</firstName><lastName>Doe</lastName><state>CA</state></root>
```

On `200 OK` responses, the proxy runs four policies in order:

1. `EV-Parse-XML-Fields` extracts `/root/city` and `/root/state` into `mock.city` and `mock.state`.
2. `X2J-XML-to-JSON` converts the XML response body into JSON.
3. `EV-Parse-JSON-Fields` extracts `$.root.firstName` and `$.root.lastName` into `mock.firstName` and `mock.lastName`.
4. `AM-Set-Headers` copies all four extracted flow variables into HTTP response headers.

## Screencast

[![Extract Variables and Set Headers video walkthrough](https://img.youtube.com/vi/xQPd4M08Wm4/0.jpg)](https://www.youtube.com/watch?v=xQPd4M08Wm4&list=PLIivdWyY5sqJCRHhuNgWXhISaBkGINFGp)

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
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=extract-variables/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to the `extract-variables` directory:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/extract-variables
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

Or inspect the converted JSON body and extracted response headers manually with `curl`:

```bash
curl -i "https://$APIGEE_HOST/v1/samples/extract-variables"
```

## Cleanup

To undeploy and delete the `extract-variables` API proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up.sh
```
