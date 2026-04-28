#!/usr/bin/env bash
set -euo pipefail

ROSA_CONTEXT=${ROSA_CONTEXT:-rosa}
ARO_CONTEXT=${ARO_CONTEXT:-aro}
NAMESPACE=${NAMESPACE:-confluent}

helm repo add confluentinc https://packages.confluent.io/helm
helm repo update

oc --context "$ROSA_CONTEXT" new-project "$NAMESPACE" || true
oc --context "$ARO_CONTEXT" new-project "$NAMESPACE" || true

helm upgrade --install confluent-operator confluentinc/confluent-for-kubernetes \
  --namespace "$NAMESPACE" \
  --kube-context "$ROSA_CONTEXT"

helm upgrade --install confluent-operator confluentinc/confluent-for-kubernetes \
  --namespace "$NAMESPACE" \
  --kube-context "$ARO_CONTEXT"
