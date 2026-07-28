#!/usr/bin/env bash
set -e

# ==============================================================================
# Dynatrace OneAgent Deployment Script for OpenShift APIM Self-Hosted Gateway
# ==============================================================================

ENVIRONMENT="${ENVIRONMENT:-dev}"
APIM_NAME="${APIM_NAME:-apim-aep-${ENVIRONMENT}-use2-001}"
OPENSHIFT_NAMESPACE="${OPENSHIFT_NAMESPACE:-apim-gateway-${ENVIRONMENT}}"
OPENSHIFT_SERVER="${OPENSHIFT_SERVER:-https://api.openshift.yourdomain.com:6443}"
MANIFEST_FILE="${MANIFEST_FILE:-manifests/dynatrace-oneagent.yaml}"

echo "======================================================================"
echo "🚀 Starting Dynatrace OneAgent Deployment"
echo "   Environment:         ${ENVIRONMENT}"
echo "   Target APIM Gateway: ${APIM_NAME}"
echo "   OpenShift Namespace: ${OPENSHIFT_NAMESPACE}"
echo "   OpenShift Server:    ${OPENSHIFT_SERVER}"
echo "======================================================================"

# 1. Authenticate to OpenShift (if token is provided)
if [ -n "${OPENSHIFT_TOKEN}" ]; then
  echo "🔐 Authenticating to OpenShift cluster..."
  oc login "${OPENSHIFT_SERVER}" --token="${OPENSHIFT_TOKEN}" --insecure-skip-tls-verify=true > /dev/null
else
  echo "ℹ️  No OPENSHIFT_TOKEN provided. Assuming active 'oc' session..."
fi

# 2. Ensure target namespace exists and set context
echo "📁 Setting context to namespace '${OPENSHIFT_NAMESPACE}'..."
oc project "${OPENSHIFT_NAMESPACE}" || oc new-project "${OPENSHIFT_NAMESPACE}"

# 3. Create Artifactory credentials secret (if user/token provided)
if [ -n "${JFROG_USER}" ] && [ -n "${JFROG_TOKEN}" ]; then
  echo "🔐 Provisioning Artifactory credentials secret..."
  oc create secret generic artifactory-credentials \
    --from-literal=username="${JFROG_USER}" \
    --from-literal=password="${JFROG_TOKEN}" \
    --dry-run=client -o yaml | oc apply -f -
fi

# 4. Apply Kubernetes Manifests
if [ -f "${MANIFEST_FILE}" ]; then
  echo "📄 Applying Dynatrace OneAgent manifest (${MANIFEST_FILE})..."
  oc apply -f "${MANIFEST_FILE}" -n "${OPENSHIFT_NAMESPACE}"
else
  echo "❌ Manifest file '${MANIFEST_FILE}' not found!"
  exit 1
fi

# 5. Verify Rollout & Gateway Health
echo "⏳ Checking OneAgent DaemonSet Rollout Status..."
oc rollout status daemonset/dynatrace-oneagent -n "${OPENSHIFT_NAMESPACE}" --timeout=300s

echo "🔍 Verifying APIM Self-Hosted Gateway pods for app '${APIM_NAME}'..."
oc get pods -n "${OPENSHIFT_NAMESPACE}" -l "app=${APIM_NAME}" || true

echo "======================================================================"
echo "✅ Dynatrace OneAgent deployment completed successfully!"
echo "======================================================================"
