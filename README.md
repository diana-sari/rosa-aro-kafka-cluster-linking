# ROSA to ARO Kafka Cluster Linking migration lab

## What this is

This is a lab for testing Confluent Kafka Cluster Linking between ROSA and ARO.

It is not a generic StatefulSet migration tool. Instead, it uses Kafka as a concrete stateful workload to show the application-native migration pattern: deploy the target workload, replicate data, validate lag, and cut over.

The specific commands are Confluent-specific. The pattern is useful when discussing stateful workload migration across managed OpenShift clusters.

Validated path:

```text
ROSA Kafka source cluster
  -> OpenShift Route-based Kafka external listener with TLS
  -> ARO Kafka destination cluster
  -> Cluster Link
  -> mirror topic
  -> promote mirror topic for cutover
```

## What this proves

This lab proves an **application-native stateful migration pattern**:

- Kafka can run on ROSA and ARO as independent Confluent Platform clusters.
- ARO can reach ROSA Kafka bootstrap and broker routes on port 443.
- Confluent Cluster Linking can mirror a ROSA topic into ARO.
- Mirror lag can reach `0`.
- The ARO mirror topic can be promoted and become writable after cutover.

## What this does not prove

This is **not** generic Kubernetes StatefulSet live migration.

It does not prove:

- live-moving a `StatefulSet` object between clusters;
- live-moving an AWS EBS PVC to Azure Disk;
- transparent pod relocation across ROSA and ARO;
- block-level volume replication across clouds.

> For stateful workloads on managed OpenShift, the safer pattern is to deploy the target application on the destination cluster, replicate state using the application’s native replication mechanism, validate lag/health, then cut over traffic.

## Repo structure

```text
.
├── README.md
├── docs
│   ├── 00-scope-and-positioning.md
│   ├── 01-prereqs.md
│   ├── 02-runbook-rosa-to-aro.md
│   ├── 03-validation-and-cutover.md
│   └── 04-troubleshooting-notes.md
├── manifests
│   ├── aro/kafka-destination.yaml
│   └── rosa
│       ├── kafka-source.yaml
│       └── kafka-source-routes-tls.yaml
└── scripts
    ├── 00-set-env-example.sh
    ├── 01-install-cfk.sh
    ├── 02-apply-openshift-scc.sh
    ├── 03-create-lab-ca.sh
    └── 04-copy-rosa-ca-to-aro-brokers.sh
```

## Quick start

```bash
oc login <ROSA_API_URL> --token=<ROSA_TOKEN>
oc config rename-context $(oc config current-context) rosa

oc login <ARO_API_URL> --token=<ARO_TOKEN>
oc config rename-context $(oc config current-context) aro

bash scripts/01-install-cfk.sh
bash scripts/02-apply-openshift-scc.sh

oc --context rosa apply -n confluent -f manifests/rosa/kafka-source.yaml
oc --context aro apply -n confluent -f manifests/aro/kafka-destination.yaml
```

Then follow the full runbook in [`docs/02-runbook-rosa-to-aro.md`](docs/02-runbook-rosa-to-aro.md).

## Upstream references

- CFK OpenShift Routes: <https://docs.confluent.io/operator/current/co-routes.html>
- CFK Cluster Linking: <https://docs.confluent.io/operator/current/co-link-clusters.html>
- Cluster Linking CLI commands: <https://docs.confluent.io/platform/current/multi-dc-deployments/cluster-linking/commands.html>
- CFK network encryption and auto-generated TLS certs: <https://docs.confluent.io/operator/current/co-network-encryption.html>
