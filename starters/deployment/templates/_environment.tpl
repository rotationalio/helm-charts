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
    {{ include "<CHARTNAME>.valueFromSecret" (list .Values.app.database.URL .Values.secrets.databaseURL.secretKey .) | nindent 4 }}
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
Sets an environment variable from a {value, secretKeyRef} setting: the value if set,
and otherwise a Secret key. The secretKeyRef may be null or give only a name or a key;
the Secret is then the one named for the release, and the key the one passed in.

{{ include "<CHARTNAME>.valueFromSecret" (list .Values.app.setting "DEFAULT_KEY" .) }}
*/}}
{{- define "<CHARTNAME>.valueFromSecret" -}}
{{- $setting := index . 0 -}}
{{- $defaultKey := index . 1 -}}
{{- $ := index . 2 -}}
{{- if $setting.value -}}
value: {{ $setting.value | quote }}
{{- else -}}
{{- $ref := $setting.secretKeyRef | default dict -}}
valueFrom:
  secretKeyRef:
    name: {{ $ref.name | default (include "<CHARTNAME>.fullname" $) }}
    key: {{ $ref.key | default $defaultKey }}
{{- end -}}
{{- end -}}
