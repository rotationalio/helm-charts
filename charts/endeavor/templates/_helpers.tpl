{{/*
Expand the name of the chart.
*/}}
{{- define "endeavor.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "endeavor.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "endeavor.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "endeavor.labels" -}}
helm.sh/chart: {{ include "endeavor.chart" . }}
{{ include "endeavor.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "endeavor.selectorLabels" -}}
app.kubernetes.io/name: {{ include "endeavor.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
The Secret that holds the database URL. A Secret created by this chart or named in
the values wins; otherwise, when Genoa is enabled, it is the Secret Genoa writes.
*/}}
{{- define "endeavor.databaseURLSecretName" -}}
{{- if and .Values.secrets.create (or .Values.secrets.databaseURL.value (not .Values.genoa.enabled)) -}}
{{ include "endeavor.fullname" . }}
{{- else if and .Values.secrets.databaseURL.secretName (not .Values.secrets.create) -}}
{{ .Values.secrets.databaseURL.secretName }}
{{- else if .Values.genoa.enabled -}}
{{ include "genoa.releaseName" .Subcharts.genoa }}
{{- else -}}
{{ include "endeavor.fullname" . }}
{{- end -}}
{{- end -}}

{{- define "endeavor.hostname" -}}
{{- if hasPrefix "https://" .Values.endeavor.origin  -}}
{{ trimPrefix "https://" .Values.endeavor.origin }}
{{- else if hasPrefix "http://" .Values.endeavor.origin -}}
{{ trimPrefix "http://" .Values.endeavor.origin }}
{{- else if hasPrefix "//" .Values.endeavor.origin -}}
{{ trimPrefix "//" .Values.endeavor.origin }}
{{- else -}}
{{ .Values.endeavor.origin }}
{{- end -}}
{{- end -}}

{{- define "endeavor.cofferKeysSecretName" -}}
{{- if .Values.secrets.cofferKeys.secretName -}}
{{ .Values.secrets.cofferKeys.secretName }}
{{- else if and .Values.genoa.enabled (not (and .Values.secrets.create .Values.secrets.cofferKeys.value)) -}}
{{ include "genoa.releaseName" .Subcharts.genoa }}
{{- else -}}
{{ include "endeavor.databaseURLSecretName" . }}
{{- end -}}
{{- end -}}

