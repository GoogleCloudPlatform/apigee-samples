<!--
 Copyright 2025 Google LLC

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

# Apigee Extension Processor - gRPC

This sample demonstrates how to apply [Apigee API Management](https://cloud.google.com/apigee/docs/api-platform/get-started/what-apigee) policies to services behind [Google Cloud Load Balancing](https://cloud.google.com/load-balancing/docs/load-balancing-overview) using a gRPC backend deployed on Cloud Run. By attaching a [Service Extension](https://cloud.google.com/service-extensions/docs/overview) to an External Global Load Balancer, gRPC (HTTP/2) requests and responses are routed through the Apigee runtime for policy enforcement.

With the Extension Processor, you can inspect and modify headers, validate API keys, and enforce quotas across unary and streaming gRPC services without re-architecting the backend.

**Compatibility:** Apigee X only (uses Google Cloud Load Balancing Service Extensions).

For background, see [Apigee Extension Processor](https://cloud.google.com/apigee/docs/api-platform/service-extensions/extension-processor-overview) and [Cloud Load Balancing Service Extensions](https://cloud.google.com/service-extensions/docs/lb-extensions-overview).

## Prerequisites

1. [Provision Apigee X](https://cloud.google.com/apigee/docs/api-platform/get-started/provisioning-intro)
2. Have access to deploy API Proxies in Apigee,
3. Have access to create Environments and Environment Groups in Apigee
4. Have access to create API Products, Developers, and Developer Apps in Apigee
5. Have access to provision Load Balancer Resources (ip address, forwarding rule, url map, backend service, NEGs, etc)
6. Have access to create Load Balancer Service Extensions
7. Make sure the following tools are available in your terminal's $PATH (Cloud Shell has these preconfigured)
    * [gcloud SDK](https://cloud.google.com/sdk/docs/install)
    * curl
    * jq

   
## Quickstart with Cloud Shell

Launch the interactive Cloud Shell tutorial to walk through this sample step by step:

[![Open in Cloud Shell](https://gstatic.com/cloudssh/images/open-btn.svg)](https://ssh.cloud.google.com/cloudshell/open?cloudshell_git_repo=https://github.com/GoogleCloudPlatform/apigee-samples&cloudshell_git_branch=main&cloudshell_workspace=.&cloudshell_tutorial=extension-processor-grpc/docs/cloudshell-tutorial.md)


## Configure Environment

1.  **Authenticate:**  
    Ensure your active GCP account is selected
    ```bash
    gcloud auth login
    ```

2.  **Navigate:**  
    Change to the project directory.
    ```bash
    cd extension-processor-grpc
    ```

3.  **Install grpcurl tool**
    ```bash
    ./download-and-install-grpcurl.sh
    ```
    Add it to your $PATH
    ```bash
    export PATH="$HOME/.grpcurl/bin:${PATH}"
    ```

4.  **Configure and Source Environment:**  
    Edit `env.sh` with your settings.
    
    Then, source it to apply the settings:
    ```bash
    source ./env.sh
    ```


## Deploy gRPC backend-service

In this step, let's deploy a sample gRPC service to Cloud Run.

```bash
./1-create-grpc-service.sh
```

Once the deployment is complete, it will print out the hostname for the gRPC service.

Export `$CR_HOSTNAME` variable that was output by the script.

```shell
export CR_HOSTNAME="..."
```

Then, use the following commands to test it out:

```bash
export ID_TOKEN=$(gcloud auth print-identity-token)
```

```bash
grpcurl -H "Authorization: Bearer ${ID_TOKEN}" \
   ${CR_HOSTNAME}:443 \
   helloworld.Greeter.SayHello
```

You can also try sending a request the `CountTo` RPC to test response streaming: 

```bash
grpcurl -H "Authorization: Bearer ${ID_TOKEN}" \
        -d '{"to":5}' \
        ${CR_HOSTNAME}:443 helloworld.Greeter.CountTo
```

## Create External Global Load Balancer

In this step, we will disable direct external access to the gRPC service, and instead expose it through a Load Balancer.

This will allow us to later apply Apigee API Management policies to this gRPC service (through a Service Extension).

The initial architecture will look like this:

<img src="images/cloud-load-balancer-request-response.png" alt="External Load Balancer request and response flow" width="550"/>

So, let's create a new **GCP External Global Load Balancer** that uses a **Serverless Network Endpoint Group (NEG)** pointing to the gRPC service.

1.  **Run the script:**
    ```bash
    ./2-create-load-balancer.sh
    ```
    This script outputs the load balancer's hostname.

    Export the `$LB_HOSTNAME` variable printed by the script:

    ```shell
    export LB_HOSTNAME="..."
    ```

    > **Note:** Provisioning the Google-managed TLS certificate takes approximately 15 minutes.
2.  **Test the gRPC service through the load balancer:**

    Send a test request through the Load Balancer URL:

    ```bash
    export ID_TOKEN=$(gcloud auth print-identity-token)
    ```
    ```bash
    grpcurl -H "Authorization: Bearer ${ID_TOKEN}" \
        ${LB_HOSTNAME}:443 \
        helloworld.Greeter.SayHello
    ```
    Expect a successful gRPC response. If you receive a **TLS error**, wait until certificate provisioning completes (about 15 minutes) and retry.

    > **Note:** An `Authorization` header with an ID token is still required here because the load balancer passes traffic directly to Cloud Run. Once the Service Extension is attached, the Apigee proxy mints and injects this token automatically.


## Create Apigee Resources

Next, let's set up your **Apigee Environment**, **API Proxy**, and **API Product** by running the following scripts.

1.  **Create and Attach Environment:**  
    Run the script to create an Apigee Environment (with the extension processor enabled) and attach it to a runtime instance:
    ```bash
    ./3-create-environment.sh
    ```

    Notice that the new environment has a special property `apigee-service-extension-enabled` set.

    This tells the Apigee runtime that this is a special environment meant for use with Service Extensions.

2.  **Create and Deploy API Proxy:**  
    Run the script to create an API proxy named `extproc-proxy` and deploy it to the new environment:
    ```bash
    ./4-create-api-proxy.sh
    ```
    The API Proxy includes a **Verify API Key** policy. This means API calls will require a valid API Key.<br /><br />
    The API Proxy also contains a policy that mints a Google Cloud Identity Token and injects the "Authorization" header for Cloud Run to use.

3.  **Create API Product:**  
    Run the script to create an API Product named `extproc-product` that includes the `extproc-proxy` API Proxy:
    ```bash
    ./5-create-api-product.sh
    ```

**Important:** API traffic is **not yet routed** through Apigee. You will configure this routing in the next step.


## Create Service Extension

Next, let's modify the External Global Load Balancer by adding a Service Extension to route traffic through the Apigee runtime.

The new architecture will look like this:

<img src="images/extension-processor-request.png" alt="Apigee Extension Processor request flow" width="600"/>

<img src="images/extension-processor-response.png" alt="Apigee Extension Processor response flow" width="600"/>

1.  **Add Service Extension:**  
    Run the script:
    ```bash
    ./6-create-service-extension.sh
    ```

    Once the Service Extension is applied to the Load Balancer, it takes about a minute to take effect.

2.  **Test the Updated Load Balancer:**  
    Run the grpcurl command:
    ```bash
    grpcurl ${LB_HOSTNAME}:443 helloworld.Greeter.SayHello
    ```
    The request is denied with an API key validation fault, confirming that traffic routes through the Apigee runtime and executes `VA-VerifyAPIKey` in `extproc-proxy`.

In the next step, you will obtain an API Key and retry this request.


## Create Developer App

Finally, let's create an Apigee Developer App, `extproc-app`, and subscribe it to the `extproc-product` API Product.<br />
Typically, API consumers create apps via a Developer Portal.<br />
For this tutorial, instead, you'll create the app directly using the [Apigee CLI](https://github.com/apigee/apigeecli).

1.  **Create the Developer App:**  
    Run the following script:
    ```bash
    ./7-create-developer-app.sh
    ```
    The script outputs the API key for the new app.

    Export the `$DEVELOPER_APP_API_KEY` variable printed by the script:
    ```shell
    export DEVELOPER_APP_API_KEY="..."
    ```

2.  **Test the Service with the API Key:**

    Run the following command to send the request:
    ```bash
    grpcurl -H "apikey: ${DEVELOPER_APP_API_KEY}" \
        ${LB_HOSTNAME}:443 helloworld.Greeter.SayHello
    ```

    Send a request to the `CountTo` RPC to test response streaming:

    ```bash
    grpcurl -H "apikey: ${DEVELOPER_APP_API_KEY}" \
            -d '{"to":5}' \
            ${LB_HOSTNAME}:443 helloworld.Greeter.CountTo
    ```

Both unary and streaming RPC calls now authenticate through Apigee and receive responses from Cloud Run.

## Cleanup

To clean up all resources created by this sample, source `env.sh` and run the cleanup scripts:

```bash
source ./env.sh
```

Then, run the following scripts to clean up the resources created earlier.

```bash
./clean-service-extension.sh
```
```bash
./clean-developer-app.sh
```
```bash
./clean-api-product.sh
```
```bash
./clean-api-proxy.sh
```
```bash
./clean-environment.sh
```
```bash
./clean-load-balancer.sh
```
```bash
./clean-grpc-service.sh
```

