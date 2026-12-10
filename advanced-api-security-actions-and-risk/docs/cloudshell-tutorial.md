<!--
 Copyright 2026 Google LLC

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

      http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
-->
<!-- cspell:ignore apigeecli apikey apiproducts asns batchcompute pentest -->
# Advanced API Security: Actions, Risk Assessment v2, and Abuse Feedback

---
This tutorial deploys a hardened AFT YAML proxy and automates Advanced API Security Risk Assessment v2 custom profiles, `batchCompute` scoring, continuous monitoring conditions, multi-condition IP and ASN Security Actions, and Abuse Detection feedback.

---

## Configure the environment

Ensure your active Google Cloud account is selected in Cloud Shell:

```sh
gcloud auth login
```

Change to the `advanced-api-security-actions-and-risk` directory:

```sh
cd advanced-api-security-actions-and-risk
```

Open `env.sh` and set `PROJECT`, `APIGEE_ENV`, and `APIGEE_HOST`:

Click <walkthrough-editor-open-file filePath="advanced-api-security-actions-and-risk/env.sh">here</walkthrough-editor-open-file> to edit `env.sh`.

Source the environment file:

```sh
source ./env.sh
```

---

## Deploy and verify

Deploy the demo proxy, configure all four Advanced API Security resources, and run the automated smoke test suite:

```sh
./deploy-advanced-api-security.sh
```

Inspect the proxy template and policy definitions directly:

- <walkthrough-editor-open-file filePath="advanced-api-security-actions-and-risk/template.yaml">template.yaml</walkthrough-editor-open-file>
- <walkthrough-editor-open-file filePath="advanced-api-security-actions-and-risk/features/advanced-api-security-demo.yaml">features/advanced-api-security-demo.yaml</walkthrough-editor-open-file>

---

## Summary

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You have configured and verified Advanced API Security Risk Assessment v2, continuous monitoring conditions, multi-condition Security Actions, and Abuse Detection feedback.

<walkthrough-inline-feedback></walkthrough-inline-feedback>

## Cleanup

Delete the security feedback entry, security action, monitoring condition, custom security profile, developer app, developer, API product, and proxy:

```bash
./clean-up-advanced-api-security.sh
```
