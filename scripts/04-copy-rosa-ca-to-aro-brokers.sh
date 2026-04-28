#!/usr/bin/env bash
set -euo pipefail

ROSA_CONTEXT=${ROSA_CONTEXT:-rosa}
ARO_CONTEXT=${ARO_CONTEXT:-aro}
NAMESPACE=${NAMESPACE:-confluent}
CA_FILE=${CA_FILE:-/tmp/rosa-cfk-ca.pem}

oc --context "$ROSA_CONTEXT" -n "$NAMESPACE" get secret ca-pair-sslcerts \
  -o jsonpath='{.data.tls\.crt}' | base64 -d > "$CA_FILE"

oc --context "$ARO_CONTEXT" -n "$NAMESPACE" create secret generic rosa-cfk-ca \
  --from-file=ca.pem="$CA_FILE" \
  --dry-run=client -o yaml | oc --context "$ARO_CONTEXT" apply -f -

for p in kafka-0 kafka-1 kafka-2; do
  echo "Copying CA to $p"
  oc --context "$ARO_CONTEXT" -n "$NAMESPACE" exec -i "$p" -- bash -c 'cat > /tmp/rosa-cfk-ca.pem' < "$CA_FILE"
done

for p in kafka-0 kafka-1 kafka-2; do
  echo "===== $p ====="
  oc --context "$ARO_CONTEXT" -n "$NAMESPACE" exec "$p" -- bash -c 'ls -l /tmp/rosa-cfk-ca.pem && head -1 /tmp/rosa-cfk-ca.pem'
done
