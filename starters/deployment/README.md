# <CHARTNAME>

Helm chart for [<CHARTNAME>](https://github.com/rotationalio/<CHARTNAME>): a Deployment with a Service and a ConfigMap for its environment.

## Install

```sh
helm repo add rotational https://helm.rotational.dev
helm install <release> rotational/<CHARTNAME> --values my-values.yaml
```

## Expose the service

Enable one of the two; enabling both is an error.

- `ingress`: a Traefik `IngressRoute`. Set `ingress.hostname`.
- `httpRoute`: a Gateway API `HTTPRoute`, for clusters with the Gateway API resources and a controller. Set `httpRoute.parentRefs` to the Gateway.

## Secrets

By default the chart reads the database URL from an existing Secret named for the release, under the key `DATABASE_URL`. To read another Secret, set `app.database.URL.secretKeyRef` to `{name: ..., key: ...}`. To have the chart create the Secret, set `secrets.create` and `secrets.databaseURL.value`.

## Upgrading

There are no breaking changes yet.
