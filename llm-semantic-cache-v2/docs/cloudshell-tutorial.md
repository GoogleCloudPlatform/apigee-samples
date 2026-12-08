# Semantic Cache

This sample performs semantic cache lookups for LLM responses using Apigee's `SemanticCacheLookup` and `SemanticCachePopulate` policies backed by Vertex AI Vector Search. The proxy is defined with Apigee Feature Templates (`template.yaml` and `features/llm-semantic-cache.yaml`) and deployed directly with `gcloud`.

Let's get started!

---

## Prepare project dependencies

### 1. Select the project with an active Apigee instance

<walkthrough-project-setup></walkthrough-project-setup>

### 2. Ensure you have an active GCP account selected in the Cloud Shell

```sh
gcloud auth login
```

### 3. Set the active project in the Cloud Shell

```sh
gcloud config set project <walkthrough-project-id/>
```

### 4. Enable the Services required to deploy this sample

```sh
gcloud services enable compute.googleapis.com aiplatform.googleapis.com storage.googleapis.com integrations.googleapis.com --project <walkthrough-project-id/>
```

## Set environment variables

### 1. Edit the following variables in the `env.sh` file

Open the environment variables file <walkthrough-editor-open-file filePath="llm-semantic-cache-v2/env.sh">env.sh</walkthrough-editor-open-file> and set the following variables:

- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="PROJECT_ID_TO_SET">PROJECT</walkthrough-editor-select-regex>. The value should be <walkthrough-project-id/>.
- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="REGION_TO_SET">REGION</walkthrough-editor-select-regex> to deploy the Vector Search Index. It should be the same region as your Apigee instance.
- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="MODEL_ID_TO_SET">MODEL_ID</walkthrough-editor-select-regex> to send generative prompts to. For example, `gemini-2.5-flash`.
- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="EMBEDDINGS_MODEL_ID_TO_SET">EMBEDDINGS_MODEL_ID</walkthrough-editor-select-regex> to generate embeddings with. For example, `text-embedding-005`.
- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="NEAREST_NEIGHBOR_DISTANCE_TO_SET">NEAREST_NEIGHBOR_DISTANCE</walkthrough-editor-select-regex> for nearest neighbor lookups. Higher values require prompts to be closer in meaning to count as a cache hit. For example, `0.95`.
- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="CACHE_ENTRY_TTL_SEC_TO_SET">CACHE_ENTRY_TTL_SEC</walkthrough-editor-select-regex> to assign TTL for cache entries in seconds. For example, `60`.
- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="APIGEE_HOST_TO_SET">APIGEE_HOST</walkthrough-editor-select-regex> of your Apigee instance. For example, `my-test.nip.io`.
- Set <walkthrough-editor-select-regex filePath="llm-semantic-cache-v2/env.sh" regex="APIGEE_ENV_TO_SET">APIGEE_ENV</walkthrough-editor-select-regex> to deploy the sample Apigee artifacts. For example, `dev-env`.

### 2. Source environment variables

```sh
cd llm-semantic-cache-v2 && source ./env.sh
```

## Create and deploy a Vector Search index

### 1. Create an index

The following `curl` command creates an index that supports streaming updates:

```sh
ACCESS_TOKEN=$(gcloud auth print-access-token) && curl --location --request POST "https://$REGION-aiplatform.googleapis.com/v1/projects/$PROJECT/locations/$REGION/indexes" --header "Authorization: Bearer $ACCESS_TOKEN" --header 'Content-Type: application/json' --data-raw '{"displayName": "semantic-cache-index", "description": "semantic-cache-index", "metadata": {"config": {"dimensions": "768","approximateNeighborsCount": 150,"distanceMeasureType": "DOT_PRODUCT_DISTANCE","featureNormType": "NONE","algorithmConfig": {"treeAhConfig": {"leafNodeEmbeddingCount": "10000","fractionLeafNodesToSearch": 0.05}},"shardSize": "SHARD_SIZE_MEDIUM"}},"indexUpdateMethod": "STREAM_UPDATE"}'
```

### 2. Create an index endpoint

```sh
gcloud ai index-endpoints create --display-name=semantic-cache-index-endpoint --public-endpoint-enabled --region="$REGION" --project="$PROJECT"
```

### 3. Deploy index to the endpoint

```sh
INDEX_ENDPOINT_ID=$(gcloud ai index-endpoints list --project="$PROJECT" --region="$REGION" --format="json" | jq -r 'first(.[] | select(.displayName=="semantic-cache-index-endpoint") | .name | split("/") | .[5]) // empty') && INDEX_ID=$(gcloud ai indexes list --project="$PROJECT" --region="$REGION" --format="json" | jq -r 'first(.[] | select(.displayName=="semantic-cache-index") | .name | split("/") | .[5]) // empty') && gcloud ai index-endpoints deploy-index "$INDEX_ENDPOINT_ID" --deployed-index-id=semantic_cache_index_endpoint_deployment --display-name=semantic-cache-index-endpoint-deployment --index="$INDEX_ID" --region="$REGION" --project="$PROJECT"
```

**Important:** Initial deployment of an index to an endpoint typically takes between 20 and 30 minutes. You can check the status of the operation using the command provided in the output from the previous step.

## Deploy sample artifacts

### Execute deployment script

`deploy-llm-semantic-cache-v2.sh` creates the `ai-client` service account (if not already present), grants required Vertex AI roles, deploys the proxy from `template.yaml` using `gcloud`, and deploys the Application Integration cleanup workflow:

```sh
./deploy-llm-semantic-cache-v2.sh
```

## Congratulations

<walkthrough-conclusion-trophy></walkthrough-conclusion-trophy>

You're all set!

You can now go back to the [notebook](https://github.com/GoogleCloudPlatform/apigee-samples/blob/main/llm-semantic-cache-v2/llm_semantic_cache_v2.ipynb) to test the sample, or run `./test/smoke.sh`.

**Don't forget to clean up after yourself.** Execute the following script to undeploy and delete all sample resources:

```sh
./undeploy-llm-semantic-cache-v2.sh
```
