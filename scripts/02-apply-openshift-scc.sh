#!/usr/bin/env bash
set -euo pipefail

ROSA_CONTEXT=${ROSA_CONTEXT:-rosa}
ARO_CONTEXT=${ARO_CONTEXT:-aro}
NAMESPACE=${NAMESPACE:-confluent}

oc --context "$ROSA_CONTEXT" adm policy add-scc-to-user anyuid -z confluent-for-kubernetes -n "$NAMESPACE"
oc --context "$ARO_CONTEXT" adm policy add-scc-to-user anyuid -z confluent-for-kubernetes -n "$NAMESPACE"

oc --context "$ROSA_CONTEXT" adm policy add-scc-to-user anyuid -z default -n "$NAMESPACE"
oc --context "$ARO_CONTEXT" adm policy add-scc-to-user anyuid -z default -n "$NAMESPACE"

oc --context "$ROSA_CONTEXT" -n "$NAMESPACE" rollout restart deploy/confluent-operator || true
oc --context "$ARO_CONTEXT" -n "$NAMESPACE" rollout restart deploy/confluent-operator || true
