{{/*
Honu pods are configured primarily through the environment. Environment variables
from the values.yaml file are defined here and provided as configuration to the pod.
*/}}
{{- define "honu.environment" -}}
env:
  - name: HONU_PID
    value: {{ .Values.honu.pid | quote }}
  - name: HONU_REGION
    value: {{ required "honu.region is required" .Values.honu.region | quote }}
  - name: HONU_MAINTENANCE
    value: {{ .Values.honu.maintenance | quote }}
  - name: HONU_LOG_LEVEL
    value: {{ .Values.honu.logLevel | quote }}
  - name: HONU_CONSOLE_LOG
    value: {{ .Values.honu.consoleLog | quote }}
  - name: HONU_GOOGLE_LOG
    value: {{ .Values.honu.googleLog | quote }}
  - name: HONU_BIND_ADDR
    value: ":{{ .Values.service.port }}"
  - name: HONU_READ_TIMEOUT
    value: {{ .Values.honu.readTimeOut | quote }}
  - name: HONU_WRITE_TIMEOUT
    value: {{ .Values.honu.writeTimeOut | quote }}
  - name: HONU_IDLE_TIMEOUT
    value: {{ .Values.honu.idleTimeOut | quote }}
  - name: HONU_MAX_DOCUMENT_SIZE
    value: {{ .Values.honu.maxDocumentSize | int64 | quote }}
  - name: HONU_STORE_READONLY
    value: {{ .Values.honu.store.readOnly | quote }}
  - name: HONU_DATA_DIR
    value: {{ .Values.honu.store.dataDir | quote }}
  {{- $user := .Values.honu.auth.adminUsername }}
  {{- $pass := .Values.honu.auth.adminPassword }}
  {{- if ne (empty (or $user.secretKeyRef $user.value)) (empty (or $pass.secretKeyRef $pass.value)) }}
  {{- fail "set both honu.auth.adminUsername and honu.auth.adminPassword, or neither" }}
  {{- end }}
  {{- if or $user.secretKeyRef $user.value }}
  - name: HONU_AUTH_ADMIN_USERNAME
    {{- if $user.secretKeyRef }}
    valueFrom:
      secretKeyRef:
        {{- toYaml $user.secretKeyRef | nindent 8 }}
    {{- else }}
    value: {{ $user.value | quote }}
    {{- end }}
  - name: HONU_AUTH_ADMIN_PASSWORD
    {{- if $pass.secretKeyRef }}
    valueFrom:
      secretKeyRef:
        {{- toYaml $pass.secretKeyRef | nindent 8 }}
    {{- else }}
    value: {{ $pass.value | quote }}
    {{- end }}
  {{- end }}
  - name: HONU_AUTH_TOKEN_LIFETIME
    value: {{ .Values.honu.auth.tokenLifetime | quote }}
  - name: HONU_AUTH_KEY_LEAD_TIME
    value: {{ .Values.honu.auth.keyLeadTime | quote }}
  - name: HONU_AUTH_KEY_LIFETIME
    value: {{ .Values.honu.auth.keyLifetime | quote }}
  {{- if .Values.honu.tls.secretName }}
  - name: HONU_TLS_CHAIN_PATH
    value: {{ printf "%s/%s" .Values.honu.tls.mountPath .Values.honu.tls.key | quote }}
  - name: HONU_TLS_VERIFY_CLIENTS
    value: {{ .Values.honu.tls.verifyClients | quote }}
  {{- else if .Values.honu.tls.verifyClients }}
  {{- fail "honu.tls.verifyClients requires honu.tls.secretName" }}
  {{- end }}
  {{- include "opentelemetry.environment" . | nindent 2 -}}
{{- end -}}
