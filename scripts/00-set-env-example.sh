#!/usr/bin/env bash
set -euo pipefail

# Copy this file to env.sh and update values for your lab.
export ROSA_CONTEXT="rosa"
export ARO_CONTEXT="aro"
export NAMESPACE="confluent"
export ROSA_APPS_DOMAIN="<ROSA_APPS_DOMAIN>"
export ROSA_SOURCE_CLUSTER_ID="<ROSA_SOURCE_CLUSTER_ID>"
