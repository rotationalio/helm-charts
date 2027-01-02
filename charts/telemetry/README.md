# Telemetry

A library chart with helpers that configure the OpenTelemetry environment variables of a deployment.

## Usage

Add the chart as a dependency:

```yaml
dependencies:
  - name: telemetry
    version: 1.0.0
    repository: https://helm.rotational.dev
```

Pin an exact version. [Telemetry's releases](https://github.com/rotationalio/helm-charts/releases?q=telemetry) list the versions.

Then include the variables in the container's `env` list:

```yaml
{{- include "telemetry.environment" . | nindent 2 }}
```

The helper reads the `opentelemetry` key of your chart's values. See [`values.yaml`](values.yaml) for the fields.

## Upgrading from the `opentelemetry` chart

This chart was named `opentelemetry` up to version 1.1.0. Change the dependency's `name` and `repository`, and rename `opentelemetry.environment` to `telemetry.environment` in your templates. The `opentelemetry` values key has not changed.
