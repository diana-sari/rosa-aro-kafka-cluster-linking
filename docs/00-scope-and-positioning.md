# Scope and positioning

## Why this lab exists

Stateful workload migration across managed OpenShift clusters is mostly about separating two things: recreating the Kubernetes objects on the target cluster, and safely moving the application data.

For a `StatefulSet`, the hard part is not usually the YAML. The hard part is keeping the data consistent while users or applications are still writing to it. Because of that, a generic “live move this StatefulSet and its PVCs from one cloud to another” is not the recommended pattern in this scenario.

For important stateful systems, the more practical pattern is application-native replication, validation, and controlled cutover.

Kafka is a good example. It runs on Kubernetes as a `StatefulSet`, but the safer migration path is not raw PVC movement, but rather Kafka-native replication.

This lab validates a pattern where:

1. the source Kafka cluster continues running on ROSA;
2. a fresh destination Kafka cluster runs on ARO;
3. the source topic is mirrored into the destination with Confluent Cluster Linking;
4. lag is validated;
5. the destination mirror topic is promoted;
6. applications can write to the destination cluster after cutover.

## What this proves

```text
source StatefulSet stays online
new destination StatefulSet is deployed
state replicates continuously
lag reaches zero
destination is promoted
new writes happen on destination
```

## What this does not prove

- generic StatefulSet live migration;
- cloud disk live migration across AWS and Azure;
- PVC-level migration from EBS to Azure Disk;
- transparent cross-cluster pod relocation;
- no-downtime migration for arbitrary stateful workloads.

## Migration pattern by workload type

| Workload type | Better migration pattern |
|---|---|
| Kafka / Confluent | Cluster Linking, MirrorMaker 2, Replicator |
| PostgreSQL | streaming replication, logical replication, controlled promotion |
| MySQL / MariaDB | replica promotion, backup/restore for smaller systems |
| MongoDB | replica set migration / resync |
| Elasticsearch / OpenSearch | snapshot/restore or cross-cluster replication |
| Generic PVC-backed apps | OADP/Velero backup and restore, downtime expected |
| Stateless apps | GitOps redeploy and traffic cutover |
