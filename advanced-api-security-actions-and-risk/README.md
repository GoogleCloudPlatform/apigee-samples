<!-- cspell:ignore apigeecli apikey apiproducts asns batchcompute pentest -->
# Advanced API Security: Actions, Risk Assessment v2, and Abuse Feedback

This sample demonstrates how to automate Apigee Advanced API Security via the Apigee Management API: creating custom Risk Assessment v2 profiles (including AI policy checks), running ad-hoc `batchCompute` scoring, attaching continuous monitoring conditions, managing proxy-scoped multi-condition Security Actions (IP + ASN), and configuring Abuse Detection exclusion feedback.

**Compatibility:** Requires the Advanced API Security add-on. Supported on Apigee X and Apigee Hybrid (multi-condition Security Actions require Apigee Hybrid 1.16.0+).

## What this sample demonstrates

- **Hardened assessment target (`advanced-api-security-demo`):** An AFT YAML loopback proxy with `VerifyAPIKey`, `SpikeArrest` (`UseEffectiveCount: true`), `CORS`, and `JSONThreatProtection` (`continueOnError="false"`).
- **Risk Assessment v2 custom profile (`securityProfilesV2`):** Defines weighted checks across authentication, threat protection, traffic management, CORS, and AI prompt sanitization (`sanitize-user-prompt-policy-check`), then evaluates the proxy immediately via `securityAssessmentResults:batchCompute`.
- **Continuous monitoring (`securityMonitoringConditions`):** Binds the custom v2 profile to `advanced-api-security-demo` in your environment so security scores stream into Cloud Monitoring.
- **Multi-condition Security Actions (`securityActions`):** Creates a non-destructive `flag` action matching both RFC 5737 TEST-NET-3 (`203.0.113.0/24`) and documentation ASN `64512`, scoped strictly to `advanced-api-security-demo` with a 24-hour TTL so other proxies in your environment are unaffected.
- **Abuse Detection feedback (`securityFeedback`):** Registers an `EXCLUDED_DETECTION` list (`reason: PENETRATION_TEST`) for authorized test traffic.

## Prerequisites

1. An Apigee X or Apigee Hybrid (1.16.0+) organization with the **Advanced API Security** add-on enabled.
2. `gcloud` CLI (with Apigee Feature Templates support), `curl`, and `jq`. (`apigeecli` is installed automatically if not present.)
3. IAM roles allowing proxy deployment and Advanced API Security administration (`roles/apigee.admin` and `roles/apigee.securityAdmin`, or equivalent).

## Quickstart with Cloud Shell

Launch the interactive Cloud Shell tutorial to walk through this sample step by step:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=advanced-api-security-actions-and-risk/docs/cloudshell-tutorial.md)

## Quickstart

1. Edit `env.sh` with your Google Cloud project ID, Apigee environment group hostname, and Apigee environment name, then load it:

   ```bash
   source ./env.sh
   ```

2. Deploy the demo proxy, configure all four Advanced API Security resources, and run the verification suite:

   ```bash
   ./deploy-advanced-api-security.sh
   ```

The smoke test (`./test/smoke.sh`) verifies:

- Proxy authentication (`401` without key, `200` with key).
- Risk Assessment v2 custom profile creation and live `batchCompute` scoring of `advanced-api-security-demo`.
- Security Monitoring Condition attachment.
- Multi-condition Security Action state transitions (`ENABLED` -> `DISABLED` -> `ENABLED`).
- Abuse Detection `EXCLUDED_DETECTION` feedback registration.

## Cleanup

Delete the security feedback entry, security action, monitoring condition, custom security profile, developer app, developer, API product, and proxy:

```bash
./clean-up-advanced-api-security.sh
```
