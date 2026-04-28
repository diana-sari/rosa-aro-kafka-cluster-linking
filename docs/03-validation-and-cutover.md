# Validation and cutover

## Validation checklist

### Platform health

```bash
oc --context rosa -n confluent get kafka,kraftcontroller,pods,pvc,svc,route
oc --context aro -n confluent get kafka,kraftcontroller,pods,pvc,svc
```

Expected:

```text
ROSA Kafka: RUNNING 3/3
ARO Kafka:  RUNNING 3/3
PVCs:       Bound
ROSA routes: kafka-bootstrap, kafka-0, kafka-1, kafka-2
```

### ARO to ROSA route reachability

From ARO netshoot:

```bash
nslookup kafka-bootstrap.<ROSA_APPS_DOMAIN>
nc -vz kafka-bootstrap.<ROSA_APPS_DOMAIN> 443
nc -vz kafka-b0.<ROSA_APPS_DOMAIN> 443
nc -vz kafka-b1.<ROSA_APPS_DOMAIN> 443
nc -vz kafka-b2.<ROSA_APPS_DOMAIN> 443
```

Expected: all `nc` commands succeed.

### Kafka client from ARO to ROSA

From ARO `kafka-0`:

```bash
kafka-topics \
  --bootstrap-server kafka-bootstrap.<ROSA_APPS_DOMAIN>:443 \
  --command-config /tmp/rosa-client.properties \
  --list
```

Expected: ROSA topic `orders` is visible.

### Cluster Link state

From ARO `kafka-0`:

```bash
kafka-cluster-links \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --describe \
  --link rosa-to-aro
```

Expected:

```text
link state: 'ACTIVE'
connection mode: 'OUTBOUND'
topics: [orders]
```

### Mirror topic state

```bash
kafka-mirrors \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --describe \
  --topics orders
```

Expected:

```text
State: ACTIVE
Lag: 0
Partition states: ACTIVE
```

## Planned cutover

Before cutover:

1. Stop or pause application writes to ROSA.
2. Confirm mirror lag is `0` on ARO.
3. Promote the mirror topic on ARO.
4. Point producers/consumers to the ARO Kafka bootstrap.
5. Resume writes on ARO.

Promote on ARO:

```bash
kafka-mirrors \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --promote \
  --topics orders
```

Monitor:

```bash
kafka-mirrors \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --describe \
  --topics orders
```

Expected after promotion:

```text
State: STOPPED
```

That means mirroring has stopped and the ARO topic is now writable.

Test post-cutover writes on ARO:

```bash
kafka-console-producer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic orders
```

Type:

```text
post-cutover from aro 1
post-cutover from aro 2
```

Consume from ARO:

```bash
kafka-console-consumer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic orders \
  --from-beginning \
  --timeout-ms 10000
```

Expected output includes both old ROSA-originated data and new ARO-originated post-cutover data.

## Final proof statement

We validated a Kafka stateful migration pattern from ROSA to ARO using Confluent Cluster Linking. The ROSA source topic was mirrored into ARO, lag reached zero, and the ARO mirror topic was promoted. After promotion, ARO accepted new writes, proving a controlled cutover pattern for Kafka on managed OpenShift.
