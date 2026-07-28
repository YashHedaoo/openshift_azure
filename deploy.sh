#!/usr/bin/env bash
set -e

# ==============================================================================
# Dynatrace OneAgent Deployment Script for OpenShift Cluster
# Downloads OneAgent from JFrog Artifactory & Installs on OpenShift
# ==============================================================================

ENVIRONMENT="${ENVIRONMENT:-dev}"
APP_NAME="${APP_NAME:-${APP_NAME}}"
OPENSHIFT_NAMESPACE="${OPENSHIFT_NAMESPACE:-${OPENSHIFT_NAMESPACE}}"
OPENSHIFT_SERVER="${OPENSHIFT_SERVER:-${OPENSHIFT_SERVER}}"
MANIFEST_FILE="${MANIFEST_FILE:-manifests/dynatrace-oneagent.yaml}"

# JFrog Artifactory Configuration
JFROG_URL="${JFROG_URL:-${JFROG_URL}}"
ONEAGENT_FILE_URL="${ONEAGENT_FILE_URL:-${ONEAGENT_FILE_URL}}"
INSTALLER_NAME="Dynatrace-OneAgent-Linux.sh"

echo "======================================================================"
echo "🚀 Starting Dynatrace OneAgent Download & OpenShift Deployment"
echo "   Environment:         ${ENVIRONMENT}"
if [ -n "${OPENSHIFT_NAMESPACE}" ]; then
  echo "   OpenShift Namespace: ${OPENSHIFT_NAMESPACE}"
fi
if [ -n "${OPENSHIFT_SERVER}" ]; then
  echo "   OpenShift Server:    ${OPENSHIFT_SERVER}"
fi
if [ -n "${ONEAGENT_FILE_URL}" ]; then
  echo "   JFrog Artifact URL:  ${ONEAGENT_FILE_URL}"
fi
echo "======================================================================"

# 1. Download OneAgent Installer from JFrog Artifactory
if [ -n "${ONEAGENT_FILE_URL}" ]; then
  echo "📥 Downloading Dynatrace OneAgent from JFrog Artifactory..."
  if [ -n "${JFROG_USER}" ] && [ -n "${JFROG_TOKEN}" ]; then
    curl -sS -u "${JFROG_USER}:${JFROG_TOKEN}" -X GET "${ONEAGENT_FILE_URL}" -o "${INSTALLER_NAME}"
  elif [ -n "${JFROG_TOKEN}" ]; then
    curl -sS -H "Authorization: Bearer ${JFROG_TOKEN}" -X GET "${ONEAGENT_FILE_URL}" -o "${INSTALLER_NAME}"
  else
    curl -sS -X GET "${ONEAGENT_FILE_URL}" -o "${INSTALLER_NAME}"
  fi
  chmod +x "${INSTALLER_NAME}"
  echo "✅ Downloaded ${INSTALLER_NAME} successfully."
else
  echo "ℹ️  ONEAGENT_FILE_URL not specified; skipping JFrog direct binary download step."
fi

# 2. Authenticate to OpenShift (if token and server are provided)
if [ -n "${OPENSHIFT_TOKEN}" ] && [ -n "${OPENSHIFT_SERVER}" ]; then
  echo "🔐 Authenticating to OpenShift cluster..."
  oc login "${OPENSHIFT_SERVER}" --token="${OPENSHIFT_TOKEN}" --insecure-skip-tls-verify=true > /dev/null
else
  echo "ℹ️  No OPENSHIFT_TOKEN/SERVER provided. Assuming active 'oc' session..."
fi

# 3. Ensure target namespace exists and set context
if [ -n "${OPENSHIFT_NAMESPACE}" ]; then
  echo "📁 Setting context to namespace '${OPENSHIFT_NAMESPACE}'..."
  oc project "${OPENSHIFT_NAMESPACE}" || oc new-project "${OPENSHIFT_NAMESPACE}"
fi

# 4. Provision Artifactory Credentials Secret in OpenShift (if credentials provided)
if [ -n "${JFROG_USER}" ] && [ -n "${JFROG_TOKEN}" ]; then
  echo "🔐 Provisioning Artifactory credentials secret in OpenShift..."
  if [ -n "${OPENSHIFT_NAMESPACE}" ]; then
    oc create secret generic artifactory-credentials \
      --from-literal=username="${JFROG_USER}" \
      --from-literal=password="${JFROG_TOKEN}" \
      --dry-run=client -o yaml | oc apply -n "${OPENSHIFT_NAMESPACE}" -f -
  else
    oc create secret generic artifactory-credentials \
      --from-literal=username="${JFROG_USER}" \
      --from-literal=password="${JFROG_TOKEN}" \
      --dry-run=client -o yaml | oc apply -f -
  fi
fi

# 5. Apply OneAgent Kubernetes Manifest
if [ -f "${MANIFEST_FILE}" ]; then
  echo "📄 Applying Dynatrace OneAgent manifest (${MANIFEST_FILE})..."
  if [ -n "${OPENSHIFT_NAMESPACE}" ]; then
    oc apply -f "${MANIFEST_FILE}" -n "${OPENSHIFT_NAMESPACE}"
  else
    oc apply -f "${MANIFEST_FILE}"
  fi
else
  echo "❌ Manifest file '${MANIFEST_FILE}' not found!"
  exit 1
fi

# 6. Verify Rollout Status
echo "⏳ Checking OneAgent DaemonSet Rollout Status..."
if [ -n "${OPENSHIFT_NAMESPACE}" ]; then
  oc rollout status daemonset/dynatrace-oneagent -n "${OPENSHIFT_NAMESPACE}" --timeout=300s
else
  oc rollout status daemonset/dynatrace-oneagent --timeout=300s
fi

if [ -n "${APP_NAME}" ]; then
  echo "🔍 Verifying application pods for '${APP_NAME}'..."
  if [ -n "${OPENSHIFT_NAMESPACE}" ]; then
    oc get pods -n "${OPENSHIFT_NAMESPACE}" -l "app=${APP_NAME}" || true
  else
    oc get pods -l "app=${APP_NAME}" || true
  fi
fi

echo "======================================================================"
echo "✅ Dynatrace OneAgent download & OpenShift deployment completed successfully!"
echo "======================================================================"
