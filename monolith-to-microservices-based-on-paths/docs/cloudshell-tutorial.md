# Monolith to Microservice Migration based on Paths

This sample shows how Apigee acts as a strangler-fig facade to route paths dynamically between a legacy monolith and migrated microservices using a proxy-scoped KVM.

---

## Setup instructions

1. Navigate to the `monolith-to-microservices-based-on-paths` directory:

```bash
cd monolith-to-microservices-based-on-paths
```

2. Ensure you have an active Google Cloud account selected:

```bash
gcloud auth login
```

3. Edit <walkthrough-editor-open-file filePath="monolith-to-microservices-based-on-paths/env.sh">env.sh</walkthrough-editor-open-file> to configure `PROJECT_ID`, `APIGEE_HOST`, `APIGEE_ENV`, `MICROSERVICE_PATH`, and `LEGACY_PATH`, then source it:

```bash
source ./env.sh
```

---

## Deploy Apigee Proxy and Seed KVM

Run `./setup.sh` to import and deploy the `custom-routing` Apigee Feature Template proxy via `gcloud`, create and populate the proxy-scoped `routing-rules` KVM from `proxy__custom-routing__routing-rules__kvmfile__0.json_sample`, and run the automated smoke tests:

```bash
./setup.sh
```

---

## Test the Functionality

Send requests to unrecognized, migrated, and legacy paths:

```bash
# Unrecognized path -> HTTP 404
curl -i "https://${APIGEE_HOST}/v1/samples/custom-routing/invalid-path"

# Migrated path -> Microservice target
curl -i "https://${APIGEE_HOST}/v1/samples/custom-routing/migrated"

# Legacy path -> Monolith target
curl -i "https://${APIGEE_HOST}/v1/samples/custom-routing/still/legacy"
```

You can inspect or update entries in the `routing-rules` KVM at runtime without redeploying the proxy:

```bash
TOKEN=$(gcloud auth application-default print-access-token 2>/dev/null || gcloud auth print-access-token)
apigeecli kvms entries list -p custom-routing -m routing-rules -o "$PROJECT_ID" -t "$TOKEN"
```

---

## Conclusion & Cleanup

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

To remove all provisioned artifacts, source `env.sh` and run:

```bash
./cleanup.sh
```
