# <CHARTNAME>

Helm chart for [<CHARTNAME>](https://github.com/rotationalio/<CHARTNAME>): a Deployment with a Service, a ConfigMap for its environment and an optional Traefik `IngressRoute`.

## Install

```sh
helm repo add rotational https://helm.rotational.dev
helm install <release> rotational/<CHARTNAME> --values my-values.yaml
```

## Secrets

By default the chart reads the database URL from an existing Secret named for the release, under the key `DATABASE_URL`. To read another Secret, set `app.database.URL.secretKeyRef`. To have the chart create the Secret, set `secrets.create` and `secrets.databaseURL.value`.

## Upgrading

There are no breaking changes yet.
