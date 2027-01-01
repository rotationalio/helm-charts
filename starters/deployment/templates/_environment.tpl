{{/*
Rotational pods are configured primarily through the environment. Environment variables
from the values.yaml file are defined here and provided as configuration to the pod.

Sensitive values are directly injected into the environment, whereas all other
configuration values are placed into a configmap to make configuration changes easier.
*/}}
{{- define "<CHARTNAME>.environment" -}}
envFrom:
- configMapRef:
    name: {{ include "<CHARTNAME>.configMapName" . }}
env:
  - name: {{ include "<CHARTNAME>.envvar" (list "DATABASE_URL" .) }}
    {{ include "valueFromSecret" (list .Values.app.database.URL .) | nindent 4 }}
  {{- if .Values.regioninfo.enabled }}
  {{- $configMap := default "region-info" .Values.regioninfo.configMap }}
  {{- range list "ID" "NAME" "COUNTRY" "CLOUD" "ZONE" "CLUSTER" }}
  - name: REGION_INFO_{{ . }}
    valueFrom:
      configMapKeyRef:
        name: {{ $configMap }}
        key: REGION_INFO_{{ . }}
  {{- end }}
  {{- end }}
  {{- include "telemetry.environment" . | nindent 2 }}
{{- end -}}

{{/*
Creates an environment variable name from a prefix and the variable name. The prefix
is .Values.app.prefix, or the chart name if that is empty, in upper case with hyphens
replaced by underscores. For example, with the prefix "scenario", "DATABASE_URL"
becomes "SCENARIO_DATABASE_URL". Call it with the variable name and the root context:

{{ include "<CHARTNAME>.envvar" (list "DATABASE_URL" .) }}
*/}}
{{- define "<CHARTNAME>.envvar" -}}
{{- $name := index . 0 -}}
{{- $ := index . 1 -}}
{{- default $.Chart.Name $.Values.app.prefix | upper | replace "-" "_" }}_{{ $name | upper }}
{{- end -}}

{{/*
Defines a secret key reference for the environment variable or the value if specified.
*/}}
{{- define "valueFromSecret" -}}
{{- $ := index . 1 -}}
{{- $ref := index . 0 -}}
{{- if $ref.value -}}
value: {{ $ref.value | quote }}
{{- else -}}
valueFrom:
  secretKeyRef:
    name: {{ $ref.secretKeyRef.name | default (include "<CHARTNAME>.fullname" $ ) }}
    key: {{ $ref.secretKeyRef.key }}
{{- end -}}
{{- end -}}
