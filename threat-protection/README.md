# Threat Protection

This sample shows how to implement threat protection using Apigee's [RegularExpressionProtection](https://cloud.google.com/apigee/docs/api-platform/reference/policies/regular-expression-protection) and [JSONThreatProtection](https://cloud.google.com/apigee/docs/api-platform/reference/policies/json-threat-protection-policy) policies, authored as an Apigee Feature Template and deployed with `gcloud`.

## What This Sample Demonstrates

* Blocking SQL injection keywords in both the `query` parameter and raw `request.querystring` (preventing case-variant parameter bypasses such as `?Query=delete`).
* Enforcing an explicit `application/json` `Content-Type` allowlist before `JSONThreatProtection` runs so non-JSON headers (such as `text/plain`) cannot silently bypass JSON inspection.
* Enforcing structural JSON bounds (`ObjectEntryCount: 5`, `ContainerDepth: 5`, `ArrayElementCount: 20`, key and string length limits) on `POST /echo`.
* Sanitizing threat-protection faults (`400 Bad Request`) and unexpected errors (`DefaultFaultRule`) so internal policy names are not returned to clients.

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
[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=threat-protection/docs/cloudshell-tutorial.md)

## Setup Instructions

1. Clone the `apigee-samples` repo and switch to the `threat-protection` directory:

```bash
git clone https://github.com/GoogleCloudPlatform/apigee-samples.git
cd apigee-samples/threat-protection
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
./deploy-threat-protection.sh
```

## Testing the Proxy

You can re-run the automated smoke test suite at any time:

```bash
./test/smoke.sh
```

Or run individual `curl` requests:

```bash
# Blocked by RegularExpressionProtection (400 Bad Request)
curl -i "https://$APIGEE_HOST/v1/samples/threat-protection/json?query=delete"

# Allowed by RegularExpressionProtection (200 OK)
curl -i "https://$APIGEE_HOST/v1/samples/threat-protection/json?query=select"

# Blocked by Content-Type allowlist before JSONThreatProtection (415 Unsupported Media Type)
curl -i -X POST "https://$APIGEE_HOST/v1/samples/threat-protection/echo" \
  -H 'Content-Type: text/plain' \
  -d '{"field1":"test_value1","field2":"test_value2","field3":"test_value3","field4":"test_value4","field5":"test_value5","field6":"test_value6"}'

# Blocked by JSONThreatProtection (400 Bad Request, exceeds 5 object entries)
curl -i -X POST "https://$APIGEE_HOST/v1/samples/threat-protection/echo" \
  -H 'Content-Type: application/json' \
  -d '{"field1":"test_value1","field2":"test_value2","field3":"test_value3","field4":"test_value4","field5":"test_value5","field6":"test_value6"}'

# Allowed by JSONThreatProtection (200 OK)
curl -i -X POST "https://$APIGEE_HOST/v1/samples/threat-protection/echo" \
  -H 'Content-Type: application/json' \
  -d '{"field1":"test_value1","field2":"test_value2","field3":"test_value3","field4":"test_value4","field5":"test_value5"}'
```

## Cleanup

To undeploy and delete the `threat-protection` API proxy from your Apigee organization, source `env.sh` and run:

```bash
./clean-up-threat-protection.sh
```
