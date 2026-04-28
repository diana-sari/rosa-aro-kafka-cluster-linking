# Runbook: ROSA to ARO Kafka Cluster Linking

## Terminal layout

| Terminal | Context | Purpose |
|---|---|---|
| Terminal 1 | ROSA | Source Kafka commands and producer |
| Terminal 2 | ARO | Destination Kafka commands, Cluster Link, mirror topic |
| Terminal 3 | Workstation | `oc`, `helm`, file copy, route checks |

Be explicit with `--context rosa` and `--context aro`.

## 1. Install CFK on both clusters

```bash
helm repo add confluentinc https://packages.confluent.io/helm
helm repo update

oc --context rosa new-project confluent || true
oc --context aro new-project confluent || true

helm upgrade --install confluent-operator confluentinc/confluent-for-kubernetes \
  --namespace confluent \
  --kube-context rosa

helm upgrade --install confluent-operator confluentinc/confluent-for-kubernetes \
  --namespace confluent \
  --kube-context aro
```

Validate:

```bash
helm --kube-context rosa -n confluent list
helm --kube-context aro -n confluent list
oc --context rosa -n confluent get deploy,sa,pods
oc --context aro -n confluent get deploy,sa,pods
```

## 2. Apply OpenShift SCC grants for the lab

Check the operator service account:

```bash
oc --context rosa -n confluent get deploy confluent-operator \
  -o jsonpath='{.spec.template.spec.serviceAccountName}{"\n"}'

oc --context aro -n confluent get deploy confluent-operator \
  -o jsonpath='{.spec.template.spec.serviceAccountName}{"\n"}'
```

In this lab it was `confluent-for-kubernetes`.

```bash
oc --context rosa adm policy add-scc-to-user anyuid -z confluent-for-kubernetes -n confluent
oc --context aro adm policy add-scc-to-user anyuid -z confluent-for-kubernetes -n confluent

oc --context rosa adm policy add-scc-to-user anyuid -z default -n confluent
oc --context aro adm policy add-scc-to-user anyuid -z default -n confluent

oc --context rosa -n confluent rollout restart deployment/confluent-operator
oc --context aro -n confluent rollout restart deployment/confluent-operator
```

## 3. Deploy Kafka on ROSA and ARO

```bash
oc --context rosa apply -n confluent -f manifests/rosa/kafka-source.yaml
oc --context aro apply -n confluent -f manifests/aro/kafka-destination.yaml
```

Watch:

```bash
watch -n 5 'oc --context rosa -n confluent get kafka,kraftcontroller; echo; oc --context rosa -n confluent get pods; echo; oc --context rosa -n confluent get pvc'
watch -n 5 'oc --context aro -n confluent get kafka,kraftcontroller; echo; oc --context aro -n confluent get pods; echo; oc --context aro -n confluent get pvc'
```

Expected:

```text
kafka             3/3 RUNNING
kraftcontroller   3/3 RUNNING
```

## 4. Validate local Kafka on ROSA

```bash
oc --context rosa -n confluent exec -it kafka-0 -- bash
```

Inside ROSA `kafka-0`:

```bash
kafka-topics \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --create \
  --topic orders \
  --partitions 3 \
  --replication-factor 3

kafka-console-producer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic orders
```

Type:

```text
hello from rosa 1
hello from rosa 2
hello from rosa 3
```

In another ROSA shell:

```bash
oc --context rosa -n confluent exec -it kafka-1 -- bash
kafka-console-consumer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic orders \
  --from-beginning
```

## 5. Validate local Kafka on ARO

```bash
oc --context aro -n confluent exec -it kafka-0 -- bash
```

Inside ARO `kafka-0`:

```bash
kafka-topics \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --create \
  --topic aro-local-test \
  --partitions 3 \
  --replication-factor 3

kafka-console-producer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic aro-local-test
```

Type:

```text
hello from aro 1
hello from aro 2
hello from aro 3
```

In another ARO shell:

```bash
oc --context aro -n confluent exec -it kafka-1 -- bash
kafka-console-consumer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic aro-local-test \
  --from-beginning
```

## 6. Enable ROSA external Kafka Routes with TLS

Get the ROSA apps domain:

```bash
ROSA_APPS_DOMAIN=$(oc --context rosa get ingresscontroller default -n openshift-ingress-operator \
  -o jsonpath='{.status.domain}')
echo $ROSA_APPS_DOMAIN
```

Replace `<ROSA_APPS_DOMAIN>` in `manifests/rosa/kafka-source-routes-tls.yaml`.

Create the lab CA secret on ROSA:

```bash
mkdir -p /tmp/cfk-certs
openssl req -x509 -newkey rsa:4096 \
  -keyout /tmp/cfk-certs/ca-key.pem \
  -out /tmp/cfk-certs/ca.pem \
  -days 365 \
  -nodes \
  -subj "/CN=cfk-test-ca"

oc --context rosa -n confluent create secret tls ca-pair-sslcerts \
  --cert=/tmp/cfk-certs/ca.pem \
  --key=/tmp/cfk-certs/ca-key.pem \
  --dry-run=client -o yaml | oc --context rosa apply -f -
```

Apply the TLS/Route-enabled Kafka spec:

```bash
oc --context rosa apply -n confluent -f manifests/rosa/kafka-source-routes-tls.yaml
```

Lab finding: after creating the TLS secret, restart the operator so it reconciles the new route/TLS spec.

```bash
oc --context rosa -n confluent rollout restart deploy/confluent-operator
oc --context rosa -n confluent rollout status deploy/confluent-operator
```

Validate routes:

```bash
oc --context rosa -n confluent get kafka kafka \
  -o jsonpath='generation={.metadata.generation} observed={.status.observedGeneration} phase={.status.phase}{"\n"}'
oc --context rosa -n confluent get routes
oc --context rosa -n confluent get pods
```

Expected route hosts:

```text
kafka-bootstrap.<ROSA_APPS_DOMAIN>
kafka-b0.<ROSA_APPS_DOMAIN>
kafka-b1.<ROSA_APPS_DOMAIN>
kafka-b2.<ROSA_APPS_DOMAIN>
```

## 7. Test ROSA route reachability from ARO

```bash
oc --context aro -n confluent run netshoot --rm -it --image=nicolaka/netshoot -- bash
```

Inside netshoot:

```bash
nslookup kafka-bootstrap.<ROSA_APPS_DOMAIN>
nc -vz kafka-bootstrap.<ROSA_APPS_DOMAIN> 443
nc -vz kafka-b0.<ROSA_APPS_DOMAIN> 443
nc -vz kafka-b1.<ROSA_APPS_DOMAIN> 443
nc -vz kafka-b2.<ROSA_APPS_DOMAIN> 443
openssl s_client -connect kafka-bootstrap.<ROSA_APPS_DOMAIN>:443 \
  -servername kafka-bootstrap.<ROSA_APPS_DOMAIN> \
  -showcerts
```

A self-signed verification warning is expected. DNS, TCP, and TLS handshake should work.

## 8. Export ROSA CA and copy it to ARO

```bash
oc --context rosa -n confluent get secret ca-pair-sslcerts \
  -o jsonpath='{.data.tls\.crt}' | base64 -d > /tmp/rosa-cfk-ca.pem

oc --context aro -n confluent create secret generic rosa-cfk-ca \
  --from-file=ca.pem=/tmp/rosa-cfk-ca.pem \
  --dry-run=client -o yaml | oc --context aro apply -f -
```

Copy the CA to all ARO broker pods. This matters because the link coordinator can run on any broker, and `ssl.truststore.location` must exist on that broker.

Do not use `oc cp`; the Confluent image may not have `tar`.

```bash
for p in kafka-0 kafka-1 kafka-2; do
  echo "Copying CA to $p"
  oc --context aro -n confluent exec -i $p -- bash -c 'cat > /tmp/rosa-cfk-ca.pem' < /tmp/rosa-cfk-ca.pem
done
```

## 9. Confirm ARO can use a Kafka client against ROSA

```bash
oc --context aro -n confluent exec -it kafka-0 -- bash
```

Inside ARO `kafka-0`:

```bash
cat <<'CLIENTEOF' > /tmp/rosa-client.properties
bootstrap.servers=kafka-bootstrap.<ROSA_APPS_DOMAIN>:443
security.protocol=SSL
ssl.endpoint.identification.algorithm=
ssl.truststore.type=PEM
ssl.truststore.location=/tmp/rosa-cfk-ca.pem
CLIENTEOF

kafka-topics \
  --bootstrap-server kafka-bootstrap.<ROSA_APPS_DOMAIN>:443 \
  --command-config /tmp/rosa-client.properties \
  --list
```

Expected: `orders` is listed.

## 10. Create the Cluster Link on ARO

Inside ARO `kafka-0`:

```bash
cat <<'SOURCEEOF' > /tmp/rosa-source.properties
bootstrap.servers=kafka-bootstrap.<ROSA_APPS_DOMAIN>:443
security.protocol=SSL
ssl.endpoint.identification.algorithm=
ssl.truststore.type=PEM
ssl.truststore.location=/tmp/rosa-cfk-ca.pem
SOURCEEOF

kafka-cluster-links \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --create \
  --link rosa-to-aro \
  --cluster-id <ROSA_SOURCE_CLUSTER_ID> \
  --config-file /tmp/rosa-source.properties

kafka-cluster-links \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --describe \
  --link rosa-to-aro
```

Expected:

```text
link mode: 'DESTINATION'
connection mode: 'OUTBOUND'
link state: 'ACTIVE'
```

## 11. Create the mirror topic on ARO

```bash
kafka-mirrors \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --create \
  --mirror-topic orders \
  --link rosa-to-aro
```

For this CLI version, describe using `--topics`, not `--link`:

```bash
kafka-mirrors \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --describe \
  --topics orders
```

Expected:

```text
Topic: orders
LinkName: rosa-to-aro
State: ACTIVE
Lag: 0
```

## 12. Validate live replication

On ARO:

```bash
kafka-console-consumer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic orders \
  --from-beginning
```

On ROSA:

```bash
oc --context rosa -n confluent exec -it kafka-0 -- bash
kafka-console-producer \
  --bootstrap-server kafka.confluent.svc.cluster.local:9071 \
  --topic orders
```

Type:

```text
live test from rosa 1
live test from rosa 2
live test from rosa 3
```

Expected: the ARO consumer receives the live ROSA messages.
