# Prerequisites

## Required tools

```bash
oc version
helm version
openssl version
```

Recommended:

```bash
jq --version
watch --version
```

## Cluster contexts

This runbook assumes two kubeconfig contexts:

```text
rosa
aro
```

Set them up:

```bash
oc login <ROSA_API_URL> --token=<ROSA_TOKEN>
oc config rename-context $(oc config current-context) rosa

oc login <ARO_API_URL> --token=<ARO_TOKEN>
oc config rename-context $(oc config current-context) aro
```

Validate:

```bash
oc --context rosa get clusterversion
oc --context aro get clusterversion
oc --context rosa get nodes
oc --context aro get nodes
```

## Namespace

```bash
oc --context rosa new-project confluent || true
oc --context aro new-project confluent || true
```

## Storage classes

The lab used:

| Cluster | StorageClass |
|---|---|
| ROSA | `gp3-csi` |
| ARO | `managed-csi` |

Validate:

```bash
oc --context rosa get storageclass
oc --context aro get storageclass
```

If your default storage class differs, update the manifests before applying them.

## OpenShift SCC note

The CFK operator and Kafka/KRaft workload pods used UID/GID `1001` in this lab. On OpenShift, the namespace's default restricted SCC range may reject that UID/GID.

For a quick lab, this repo grants `anyuid` to:

- `confluent-for-kubernetes` for the CFK operator;
- `default` for Kafka/KRaft workload pods.

This is lab-scoped. For production, review and tighten the security posture.
