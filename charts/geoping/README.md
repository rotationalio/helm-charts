# Geoping

Deploys [geoping](https://github.com/rotationalio/geoping), a service that reports which region answered a request and what it saw about the client. Use it to debug how traffic is routed to globally distributed clusters.

Geoping serves a web page and JSON status endpoint on port 8200 and a gRPC service on port 8100.

## Installation

Geoping needs to know which region it runs in, and reads this from a ConfigMap named `region-info` in its namespace. If your cluster does not have one, create it before installing:

```sh
kubectl create namespace rotational
kubectl create configmap region-info --namespace rotational \
    --from-literal=REGION_INFO_ID=1840030 \
    --from-literal=REGION_INFO_NAME= \
    --from-literal=REGION_INFO_COUNTRY= \
    --from-literal=REGION_INFO_CLOUD= \
    --from-literal=REGION_INFO_ZONE= \
    --from-literal=REGION_INFO_CLUSTER=rotational-lke-usa-1
```

All six keys must exist, but only `REGION_INFO_ID` needs a value. It must be a region code defined in [`go.rtnl.ai/x/region`](https://github.com/rotationalio/x/tree/main/region), or geoping will not start. Geoping derives the name, country, cloud and zone from the code if you leave them empty.

Then install the chart:

```sh
helm repo add rotational https://helm.rotational.dev
helm install geoping rotational/geoping --namespace rotational
```

To check that it is running, forward the web port:

```sh
kubectl port-forward --namespace rotational service/geoping-web 8200:8200
```

and in another terminal:

```sh
curl http://localhost:8200/v1/status
```

## Region information

| Value | Default | Description |
|---|---|---|
| `regioninfo.enabled` | `true` | Load the region from the ConfigMap. Leave this on: geoping will not start without a region. |
| `regioninfo.configMap` | `""` | Name of the ConfigMap, if it is not `region-info`. |
| `regioninfo.install` | `false` | Create the ConfigMap from `regioninfo.info` using the [regioninfo](../regioninfo/README.md) subchart. |

With `regioninfo.install: true`, an existing ConfigMap that the release did not create is left unchanged. One that the release created is updated from `regioninfo.info` on upgrade and removed on uninstall.

Geoping 1.5.0 and earlier delete the ConfigMap on the first `helm upgrade` after creating it. Upgrading to 1.5.1 keeps it, or creates it again if it is already gone.

## Ingress

The chart can create a Traefik `IngressRoute` with one hostname for the web server and another for gRPC. Set both hostnames:

```yaml
ingress:
  enabled: true
  web:
    hostname: myip.example.com
  grpc:
    hostname: geoping.example.com
  tls:
    secretName: geoping-tls
```

The route uses the `websecure` entry point by default. The secret named in `ingress.tls` must exist and cover both hostnames.

## Configuration

| Value | Default | Description |
|---|---|---|
| `geoping.maintenance` | `false` | Report the status as `maintenance` instead of `ok`. |
| `geoping.logLevel` | `info` | Log level. |
| `geoping.consoleLog` | `false` | Sets `GEOPING_CONSOLE_LOG`. |

See [`values.yaml`](values.yaml) for the remaining settings, including the image, services, probes and resources.
