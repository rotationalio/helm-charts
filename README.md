# Rotational Helm Charts

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/rotational)](https://artifacthub.io/packages/search?repo=rotational)

Helm charts for Kubernetes deployment of Rotational services.

## Usage

[Helm](https://helm.sh) must be installed to use the charts.  Please refer to
Helm's [documentation](https://helm.sh/docs) to get started.

Once Helm has been set up correctly, add the repo as follows:

```
$ helm repo add rotational https://helm.rotational.dev
```

If you had already added this repo earlier, run `helm repo update` to retrieve
the latest versions of the packages.  You can then run `helm search repo
rotational` to see the charts.

### Verifying charts

Released charts are signed, and the [public key](https://keys.openpgp.org/vks/v1/by-fingerprint/6269E722CD46D3816B2282F827460CFF74C9198B) is on keys.openpgp.org. To check a chart as you download it:

```
$ curl -fsSL https://keys.openpgp.org/vks/v1/by-fingerprint/6269E722CD46D3816B2282F827460CFF74C9198B | gpg --dearmor > rotational.gpg
$ helm pull rotational/[name] --verify --keyring rotational.gpg
```

The key fingerprint is `6269 E722 CD46 D381 6B22  82F8 2746 0CFF 74C9 198B`.

## Available Charts

### Services

- [Endeavor](charts/endeavor/README.md)
- [Quarterdeck](charts/quarterdeck/README.md)
- [Honu](charts/honu/README.md)
- [Beacon](charts/beacon/README.md)
- [Rotational API](charts/rotational-api/README.md)
- [Linode ACME Webhook for cert-manager](charts/acme-linode/README.md)
- [Geoping](charts/geoping/README.md)
- [Vanity](charts/vanity/README.md)

### Subcharts (Tools)

- [Genoa](charts/genoa/README.md)
- [Region Info](charts/regioninfo/README.md)
- [Telemetry](charts/telemetry/README.md)

## Debugging Templates

- Use `helm lint` to ensure your chart follows best practices.
- Use `helm template --debug` to render chart templates locally
- Use `helm install --dry-run --debug` to render chart locally without installing certs in the cluster, setting `--dry-run=server` will also perform any lookups on the server.

For example, to debug the Endeavor charts; in the `charts/endeavor` directory, run:

```
$ helm template --debug endeavor . --values ci/all-values.yaml
```

## Developer Guide

This section describes some of the best practices when developing charts for Rotational. Some of these best practices are rotational-specific and override the helm defaults when creating charts.

To create a new chart, run this from the repository root:

```
$ scripts/create.sh [scaffold] [name]
```

This creates `charts/[name]` from a scaffold in [`starters`](starters), with the Rotational setup and its dependencies built. The script wraps `helm create`, which on its own writes a default `Chart.yaml` and leaves `<CHARTNAME>` placeholders in some files.

The scaffold is optional and defaults to [`deployment`](starters/deployment), so `scripts/create.sh myapp` creates a Deployment chart named `myapp`.

The new chart lints and installs as it is. `ci/all-values.yaml` uses a public stand-in image, so replace it once your application has one.

Some key differences from the scaffold that `helm create` uses by default:

- A `global` values object
- `pod.annotations` instead of `podAnnotations`, and so on
- A Traefik `IngressRoute` instead of an `Ingress`, or a Gateway API `HTTPRoute` (enable one of the two)
- No `hpa.yaml` or `serviceaccount.yaml` templates
- An updated `NOTES.txt` template
- An `app` dictionary for application-specific values
- A ConfigMap for non-secret environment variables

### Shared charts and dependencies

Charts depend on the published copies of each other, so a chart changes only when you update its pin. Give every dependency an exact version from the Rotational repository:

```yaml
dependencies:
  - name: telemetry
    version: 1.0.0
    repository: https://helm.rotational.dev
```

CI rejects a version range or a `file://` path. Run `scripts/check-dependencies.sh` to check locally.

Changing a shared chart takes two pull requests:

1. Change the shared chart and merge it, which publishes the new version.
2. Update the pin in each chart that should use it, run `helm dependency update` on that chart, and bump its version.

Add the repository once with `helm repo add rotational https://helm.rotational.dev` before you build dependencies.

### Application configuration

Put values that all Rotational microservices share in `global`, and application-specific values in `app`.

Applications are configured through environment variables with a prefix: `app.prefix`, or the chart name if that is empty. Create the names with the chart's `envvar` helper:

```
{{ include "<chart>.envvar" (list "LOG_LEVEL" .) }}
```

Add configuration that is not sensitive to `templates/configmap.yaml`. The pod loads the ConfigMap with `envFrom`.

Add sensitive configuration to the `env` list in `templates/_environment.tpl`, as described below.

If a variable is in both the ConfigMap (`envFrom`) and `env`, the value in `env` wins, whichever is written first.

Telemetry has two groups of settings. The top-level `opentelemetry` key configures the OpenTelemetry SDK through the [`telemetry`](charts/telemetry/README.md) library chart. `app.telemetry` holds the application's own telemetry settings.

### Secrets

Do not hard code secrets. Give each sensitive setting a `value` and a `secretKeyRef` in the `app` values:

```yaml
app:
  database:
    URL:
      value: ""
      secretKeyRef: null  # { name: "", key: "" }
```

Render it in `_environment.tpl` with the chart's `valueFromSecret` helper, passing the setting and the key to read by default:

```
- name: {{ include "<chart>.envvar" (list "DATABASE_URL" .) }}
  {{ include "<chart>.valueFromSecret" (list .Values.app.database.URL .Values.secrets.databaseURL.secretKey .) | nindent 4 }}
```

The helper uses the first of these:

1. `value`, put directly into the environment. Do not use it for real credentials.
2. The Secret and key named by `secretKeyRef`.
3. The Secret named for the release, under the default key. A `secretKeyRef` that gives only a name or only a key takes the other from here.

Secrets are normally created in the cluster before the chart is installed. To let the chart create one, for example when Helm reads the value from a vault, describe it under `secrets`:

```yaml
secrets:
  create: true
  databaseURL:
    value: ""  # Required when create is true
    secretKey: DATABASE_URL
```

`secrets` only controls the Secret that the chart creates. `app` controls what the pod reads.

For files that are mounted from a Secret, such as signing keys, give the Secret name and mount path, as `secrets.jwks` does in the [Quarterdeck values](charts/quarterdeck/values.yaml):

```yaml
secrets:
  jwks:
    secretRef: ""  # The Secret to mount or create
    mountPath: /data/jwks
```

### Volumes and volume mounts

Define volumes and volume mounts as helpers in `_volumes.tpl`, keeping each `volume` next to its `volumeMount`:

```
{{- define "<chart>.jwks.volume" -}}
...
{{- end -}}

{{- define "<chart>.jwks.volumeMount" -}}
...
{{- end -}}
```

### Versioning

`appVersion` is the application release without the `v` prefix. The chart version describes changes to the chart, so the two do not need to match.

A change is **breaking** when a `values.yaml` file written for the previous chart version no longer works, for example because a field was renamed or a new required value has no reasonable default. A breaking change in the application is not by itself a breaking change in the chart.

| Change | Increment |
|---|---|
| Bug fix | patch |
| Any other change that is not breaking: new templates, added or removed values, dependency updates | minor |
| Breaking change | major |

While a chart is below 1.0.0, a breaking change increments the minor version instead.

Every change to a chart needs a new version, and a released version is never republished. Describe breaking changes and how to upgrade in the chart's `README.md`.
