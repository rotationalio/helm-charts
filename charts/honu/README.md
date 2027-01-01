# Honu

Adaptive consistency replication with reinforcement learning for large scale globally distributed storage.

## Installing

`honu.region` is required. Create a secret for the bootstrap admin user:

```sh
kubectl create secret generic honu-admin \
  --from-literal=username=admin --from-literal=password='<password>'
```

Then set the following values:

```yaml
honu:
  region: gcp-us-east-1b
  auth:
    adminUsername:
      secretKeyRef: {name: honu-admin, key: username}
    adminPassword:
      secretKeyRef: {name: honu-admin, key: password}
```

The admin user is only created when the replica has no users. Honu has no API to change passwords yet.

## TLS

Set `honu.tls.secretName` to a secret containing a single PEM file with the leaf certificate, intermediate CA certificates, root CA certificate and leaf private key, in that order:

```sh
kubectl create secret generic honu-tls --from-file=chain.pem
```

Honu accepts only TLS 1.3. The certificate is loaded at startup, so restart the pod after rotating it. If the ingress is enabled, Traefik must trust the CA of the chain (configure a `serversTransport`), and it cannot connect if `verifyClients` is true unless it is given a client certificate.

## Upgrading from 0.5.x

- Honu 0.9.0 does not convert data files written by earlier versions: the replica starts with empty databases. The old `honu.db` file remains on the volume but is not read.
- All data routes now require a token and are under `/v1/db/{db}`.
- `honu.store.dataPath` is replaced by `honu.store.dataDir`, and `honu.store.concurrency` is removed.
- `honu.region` is now required.

## Replicas

Honu does not replicate yet, so keep `replicaCount: 1`.
