#!/usr/bin/env bash
set -euo pipefail

ROSA_CONTEXT=${ROSA_CONTEXT:-rosa}
NAMESPACE=${NAMESPACE:-confluent}
CERT_DIR=${CERT_DIR:-/tmp/cfk-certs}

mkdir -p "$CERT_DIR"

openssl req -x509 -newkey rsa:4096 \
  -keyout "$CERT_DIR/ca-key.pem" \
  -out "$CERT_DIR/ca.pem" \
  -days 365 \
  -nodes \
  -subj "/CN=cfk-test-ca"

oc --context "$ROSA_CONTEXT" -n "$NAMESPACE" create secret tls ca-pair-sslcerts \
  --cert="$CERT_DIR/ca.pem" \
  --key="$CERT_DIR/ca-key.pem" \
  --dry-run=client -o yaml | oc --context "$ROSA_CONTEXT" apply -f -

oc --context "$ROSA_CONTEXT" -n "$NAMESPACE" get secret ca-pair-sslcerts
