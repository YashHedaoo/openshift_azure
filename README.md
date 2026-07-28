# Dynatrace OneAgent Deployment for OpenShift APIM Self-Hosted Gateway

Welcome to the **OpenShift Azure APIM Monitoring** project! This repository automates the installation, configuration, and deployment of **Dynatrace OneAgent** onto an **OpenShift cluster** hosting an **Azure API Management (APIM) Self-Hosted Gateway**.

---

## 🎯 Overview & Purpose

Modern cloud architectures deploy Azure APIM Self-Hosted Gateways into Kubernetes/OpenShift clusters to process API traffic locally on-premises or in hybrid clouds. 

To maintain full stack observability, distributed tracing, and real-time performance monitoring across API gateways, **Dynatrace OneAgent** must run on the cluster nodes.

This repository provides two automated GitHub Actions CI/CD workflows:
1. **Artifact Sync:** Downloads the Dynatrace OneAgent installer from Dynatrace and stores it securely in **JFrog Artifactory**.
2. **OpenShift Deployment:** Logins to the OpenShift cluster, provisions required secrets, and deploys the Dynatrace OneAgent `DaemonSet` into the APIM Gateway namespace.

---

## 🏗️ Architecture & Component Overview

| Component | Description |
| :--- | :--- |
| **Azure APIM Gateway** | Self-hosted API Management gateway running inside OpenShift (`apim-gateway-{env}`). |
| **Dynatrace OneAgent** | Monitoring agent deployed as a Kubernetes `DaemonSet` to automatically discover & trace API requests. |
| **JFrog Artifactory** | Internal artifact repository holding authorized binary installers (`Dynatrace-OneAgent-Linux.sh`). |
| **Red Hat OpenShift** | The container platform hosting APIM Gateways and Dynatrace OneAgent pods. |

---

## 🔄 End-to-End Workflow Diagram

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Developer / DevOps
    participant Pipe1 as 1. upload-linux-oneagent.yml
    participant DT as Dynatrace Tenant API
    participant Art as JFrog Artifactory
    participant Pipe2 as 2. build.yml
    participant OS as OpenShift Cluster

    Note over Dev, Pipe1: Phase 1: OneAgent Sync to Artifactory (Weekly / Push)
    Pipe1->>DT: Download latest Linux OneAgent installer
    Pipe1->>Art: Upload OneAgent script to internal repo

    Note over Dev, Pipe2: Phase 2: Deployment to OpenShift (Manual / Push)
    Dev->>Pipe2: Trigger Workflow (Inputs: environment, apim_name)
    Pipe2->>Pipe2: Evaluate dynamic APIM_NAME & OPENSHIFT_NAMESPACE
    Pipe2->>OS: Install 'oc' CLI & Authenticate via oc-login
    Pipe2->>OS: Provision secrets (artifactory-credentials)
    Pipe2->>OS: Apply manifest (manifests/dynatrace-oneagent.yaml)
    Pipe2->>OS: Verify DaemonSet rollout & APIM Gateway pod health
```

---

## 🛠️ Workflows Breakdown

### 1. Artifact Sync Workflow ([.github/workflows/upload-linux-oneagent.yml](file:///.github/workflows/upload-linux-oneagent.yml))
* **Purpose:** Ensures internal JFrog Artifactory repository always contains the latest verified Dynatrace installer.
* **Triggers:**
  * Push to `main` branch
  * Weekly schedule (Cron: `0 0 * * 0` - Every Sunday at midnight)
  * Manual trigger (`workflow_dispatch`)
* **Key Steps:**
  1. Downloads installer executable via Dynatrace Deployment API (`/api/v1/deployment/installer/agent/unix/default/latest`).
  2. Sets up `jf` CLI and uploads `Dynatrace-OneAgent-Linux.sh` to `generic-local-repo/dynatrace/linux`.

### 2. OpenShift Deployment Workflow ([.github/workflows/build.yml](file:///.github/workflows/build.yml))
* **Purpose:** Deploys the Dynatrace OneAgent `DaemonSet` into the target environment namespace.
* **Triggers:**
  * Push to `main` branch
  * Manual trigger (`workflow_dispatch`) with inputs:
    * `environment`: Target environment (`dev`, `qa`, or `prod`)
    * `apim_name`: Optional custom APIM instance name
* **Dynamic Variable Resolution:**
  * **`APIM_NAME`:** Evaluated in order of priority:
    $$\text{Workflow Input } \texttt{apim\_name} \longrightarrow \text{GitHub Variable } \texttt{vars.APIM\_NAME} \longrightarrow \text{Default Pattern } \texttt{apim-aep-\{env\}-use2-001}$$
  * **`OPENSHIFT_NAMESPACE`:** Dynamically formatted as `apim-gateway-{env}` (e.g. `apim-gateway-dev`, `apim-gateway-prod`).
* **Key Steps:**
  1. Installs Red Hat OpenShift CLI (`oc`) via `redhat-actions/openshift-tools-installer@v1`.
  2. Authenticates to OpenShift cluster via `redhat-actions/oc-login@v1`.
  3. Provisions required Kubernetes secrets (`artifactory-credentials`).
  4. Deploys the DaemonSet manifest ([manifests/dynatrace-oneagent.yaml](file:///manifests/dynatrace-oneagent.yaml)).
  5. Verifies DaemonSet rollout status (`oc rollout status`) and checks APIM Gateway pod status.

---

## 🔑 Environment Configuration & Secrets

Before running the workflows, ensure the following Secrets and Variables are configured in your GitHub Repository settings (**Settings -> Secrets and variables -> Actions**):

### Required GitHub Secrets

| Secret Name | Description | Example / Note |
| :--- | :--- | :--- |
| `DT_TENANT_URL` | Dynatrace environment base URL | `https://abc12345.live.dynatrace.com` |
| `DT_API_TOKEN` | Dynatrace API Token with installer download permissions | `dt0c01.sample...` |
| `JFROG_USER` | JFrog Artifactory Service Account Username | `svc-github-actions` |
| `JFROG_TOKEN` | JFrog Artifactory API Token or Password | `cmVhbGx5c2VjcmV0...` |
| `OPENSHIFT_TOKEN` | OpenShift ServiceAccount Token for authentication | `sha256~sampletoken...` |

### Optional GitHub Variables

| Variable Name | Description | Default Value |
| :--- | :--- | :--- |
| `OPENSHIFT_SERVER` | OpenShift Cluster API Endpoint | `https://api.openshift.yourdomain.com:6443` |
| `APIM_NAME` | Global default APIM instance name | `apim-aep-dev-use2-001` |

---

## 🚀 How to Run a Deployment (For New Team Members)

Follow these simple steps to manually trigger a deployment to any environment:

1. Go to the repository on GitHub.
2. Click on the **Actions** tab at the top.
3. In the left sidebar, select **Deploy Linux OneAgent to OpenShift APIM Self-Hosted Gateway**.
4. Click the **Run workflow** dropdown on the right:
   * Select the target branch (`main`).
   * Choose the **Target Environment** (`dev`, `qa`, or `prod`).
   * *(Optional)* Enter a specific **APIM Instance Name** if you are overriding the default naming scheme.
5. Click the green **Run workflow** button.

---

## 🔍 Verification & Troubleshooting

### How to verify manually via OpenShift CLI (`oc`):

```bash
# 1. Login to your OpenShift cluster
oc login --server=https://api.openshift.yourdomain.com:6443 --token=<YOUR_TOKEN>

# 2. Switch to the APIM Gateway namespace
oc project apim-gateway-dev

# 3. Check status of Dynatrace OneAgent DaemonSet pods
oc get pods -l name=dynatrace-oneagent

# 4. Check status of APIM Self-Hosted Gateway pods
oc get pods -l app=apim-aep-dev-use2-001

# 5. Inspect logs if a OneAgent pod fails to start
oc logs daemonset/dynatrace-oneagent --all-containers=true --tail=50
```

### Common Issues & Quick Fixes

* **`Unable to resolve action ...` error**: Ensure action names are precise (e.g. `redhat-actions/openshift-tools-installer@v1`).
* **`oc-login` failure / Unauthorized**: Verify `OPENSHIFT_TOKEN` in GitHub Secrets is valid and has `admin` or `edit` permissions in the target namespace (`apim-gateway-{env}`).
* **Artifactory pull failure**: Ensure `artifactory-credentials` secret was successfully created in the OpenShift namespace.
