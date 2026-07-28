# Dynatrace OneAgent Deployment for OpenShift

This repository automates downloading **Dynatrace OneAgent** binaries from **JFrog Artifactory** and deploying/installing OneAgent onto an **OpenShift cluster** in the target namespace.

---

## 🎯 Overview & Purpose

To maintain full stack observability, distributed tracing, and real-time performance monitoring across containerized workloads, **Dynatrace OneAgent** runs on cluster nodes as a Kubernetes DaemonSet.

This project provides an end-to-end deployment script and GitHub Actions workflow to:
1. Fetch the authorized Dynatrace OneAgent installer script from your internal **JFrog Artifactory** repository.
2. Authenticate to the **OpenShift Cluster** via `oc` CLI.
3. Provision Artifactory pull secrets in the target OpenShift namespace.
4. Deploy and verify the OneAgent `DaemonSet` ([manifests/dynatrace-oneagent.yaml](file:///manifests/dynatrace-oneagent.yaml)).

---

## 🏗️ Architecture & Component Overview

| Component | Description |
| :--- | :--- |
| **JFrog Artifactory** | Internal artifact repository hosting the authorized Dynatrace OneAgent Linux binaries. |
| **Dynatrace OneAgent** | Monitoring agent deployed as a Kubernetes `DaemonSet` to automatically discover & trace workloads. |
| **Red Hat OpenShift** | Container platform hosting cluster workloads and Dynatrace OneAgent pods. |

---

## 🔄 End-to-End Workflow Diagram

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Developer / DevOps
    participant Pipe as build.yml / deploy.sh
    participant Art as JFrog Artifactory
    participant OS as OpenShift Cluster

    Dev->>Pipe: Trigger Deployment (Inputs: environment, namespace, app_name)
    Pipe->>Art: Download Dynatrace-OneAgent-Linux.sh via API/curl
    Pipe->>OS: Install 'oc' CLI & Authenticate via oc-login
    Pipe->>OS: Provision secrets (artifactory-credentials) in namespace
    Pipe->>OS: Apply manifest (manifests/dynatrace-oneagent.yaml)
    Pipe->>OS: Verify DaemonSet rollout & Application pod health
```

---

## 🛠️ Deployment Breakdown

### OpenShift Deployment Workflow ([.github/workflows/build.yml](file:///.github/workflows/build.yml)) & Script ([deploy.sh](file:///deploy.sh))
* **Purpose:** Downloads OneAgent from JFrog Artifactory and deploys it to the target OpenShift namespace.
* **Triggers:**
  * Push to `main` branch
  * Manual trigger (`workflow_dispatch`) with inputs:
    * `environment`: Target environment (`dev`, `qa`, or `prod`)
    * `namespace`: Target OpenShift namespace
    * `app_name`: Target application name
* **Key Steps:**
  1. Downloads `Dynatrace-OneAgent-Linux.sh` from JFrog Artifactory using `ONEAGENT_FILE_URL` and `JFROG_USER`/`JFROG_TOKEN`.
  2. Installs Red Hat OpenShift CLI (`oc`) via `redhat-actions/openshift-tools-installer@v1`.
  3. Authenticates to OpenShift cluster via `redhat-actions/oc-login@v1`.
  4. Provisions `artifactory-credentials` secret in the target namespace.
  5. Deploys the DaemonSet manifest ([manifests/dynatrace-oneagent.yaml](file:///manifests/dynatrace-oneagent.yaml)).
  6. Verifies DaemonSet rollout status (`oc rollout status`) and checks application pod health.

---

## 🔑 Environment Configuration, Secrets & Variables

Before running the workflow, ensure the following Secrets and Variables are configured in your GitHub Repository settings (**Settings -> Secrets and variables -> Actions**):

### Required GitHub Secrets

| Secret Name | Description | Example / Note |
| :--- | :--- | :--- |
| `OPENSHIFT_TOKEN` | OpenShift ServiceAccount Token for authentication | `<YOUR_OPENSHIFT_TOKEN>` |
| `JFROG_USER` | *(Optional)* Username for JFrog Artifactory | `svc-github-actions` |
| `JFROG_TOKEN` | *(Optional)* API Token / Password for JFrog Artifactory | `<YOUR_JFROG_TOKEN>` |

### GitHub Variables

| Variable Name | Description | Example |
| :--- | :--- | :--- |
| `ONEAGENT_FILE_URL` | JFrog Artifactory download URL for Dynatrace OneAgent script | `https://artifactory.example.com/artifactory/generic-local-repo/dynatrace/linux/Dynatrace-OneAgent-Linux.sh` |
| `OPENSHIFT_SERVER` | OpenShift Cluster API Endpoint URL | `https://api.openshift.example.com:6443` |
| `OPENSHIFT_NAMESPACE` | Target namespace for deployment | `<TARGET_NAMESPACE>` |
| `APP_NAME` | Application label filter name | `<YOUR_APP_NAME>` |

---

## 🚀 How to Run a Deployment

### Option A: Via GitHub Actions UI
1. Go to the repository on GitHub.
2. Click on the **Actions** tab at the top.
3. Select **Deploy Linux OneAgent to OpenShift**.
4. Click **Run workflow**:
   * Select target branch (`main`).
   * Choose **Target Environment** (`dev`, `qa`, or `prod`).
   * *(Optional)* Enter target **Namespace** and **Application Name**.
5. Click **Run workflow**.

### Option B: Via Local Script (`deploy.sh`)
```bash
export ENVIRONMENT="dev"
export ONEAGENT_FILE_URL="https://artifactory.example.com/artifactory/generic-local-repo/dynatrace/linux/Dynatrace-OneAgent-Linux.sh"
export JFROG_USER="<YOUR_JFROG_USER>"
export JFROG_TOKEN="<YOUR_JFROG_TOKEN>"
export OPENSHIFT_SERVER="https://api.openshift.example.com:6443"
export OPENSHIFT_NAMESPACE="<TARGET_NAMESPACE>"
export OPENSHIFT_TOKEN="<YOUR_OPENSHIFT_TOKEN>"

./deploy.sh
```

---

## 🔍 Verification & Troubleshooting

### How to verify manually via OpenShift CLI (`oc`):

```bash
# 1. Login to your OpenShift cluster
oc login --server=<OPENSHIFT_SERVER_URL> --token=<YOUR_OPENSHIFT_TOKEN>

# 2. Switch to your target namespace
oc project <TARGET_NAMESPACE>

# 3. Check status of Dynatrace OneAgent DaemonSet pods
oc get pods -l name=dynatrace-oneagent

# 4. Inspect logs if a OneAgent pod fails to start
oc logs daemonset/dynatrace-oneagent --all-containers=true --tail=50
```
