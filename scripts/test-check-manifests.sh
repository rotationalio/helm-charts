#!/usr/bin/env bash
# Tests scripts/check-manifests.sh against a small chart whose options produce
# invalid YAML, invalid manifests or insecure workloads.
set -euo pipefail

check="$(cd "$(dirname "$0")" && pwd)/check-manifests.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

chart="$tmp/example"
mkdir -p "$chart/templates" "$tmp/options/common" "$tmp/options/example"
printf 'apiVersion: v2\nname: example\nversion: 0.1.0\n' > "$chart/Chart.yaml"
cat > "$chart/templates/configmap.yaml" <<'TEMPLATE'
apiVersion: v1
kind: ConfigMap
metadata:
  name: example
data:
  key: value
{{- if .Values.broken }}
 bad: indentation
{{- end }}
{{- if .Values.number }}
  number: 5
{{- end }}
{{- if .Values.duplicate }}
  key: again
{{- end }}
{{- with .Values.entryPoint }}
---
apiVersion: traefik.io/v1alpha1
kind: IngressRoute
metadata:
  name: example
spec:
  routes:
    - match: Host(`example.com`)
      kind: Rule
      {{ . }}: []
{{- end }}
{{- with .Values.workload }}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: example
spec:
  selector:
    matchLabels:
      app: example
  template:
    metadata:
      labels:
        app: example
    spec:
      containers:
        - name: example
          image: example.com/example:1.0.0
          resources:
            requests: {cpu: 10m, memory: 16Mi}
            limits: {memory: 16Mi}
          securityContext:
            runAsNonRoot: true
            readOnlyRootFilesystem: true
            privileged: {{ eq . "privileged" }}
{{- end }}
TEMPLATE

failures=0

# run <description> <expected exit status> <expected output> <known failures>
# [<kube-linter exemptions>]
run() {
  local status=0
  printf '%s\n' "$4" > "$tmp/known-failures.txt"
  printf '%s\n' "${5:-}" > "$tmp/exemptions.txt"
  CHECK_OPTIONS="$tmp/options" CHECK_KNOWN_FAILURES="$tmp/known-failures.txt" \
    CHECK_EXEMPTIONS="$tmp/exemptions.txt" \
    "$check" "$chart" > "$tmp/output" 2>&1 || status=$?
  if [[ $status -ne $2 ]] || ! grep -q -- "$3" "$tmp/output"; then
    echo "FAIL: $1: expected exit status $2 and '$3', got status $status" >&2
    cat "$tmp/output" >&2
    failures=$((failures + 1))
  else
    echo "ok: $1"
  fi
}

printf 'other: true\n' > "$tmp/options/common/harmless.yaml"
run "a chart that renders succeeds" 0 "0 errors" ""

printf 'broken: true\n' > "$tmp/options/example/broken.yaml"
run "an unlisted failure fails" 1 "example broken does not render" ""
run "a listed failure succeeds" 0 "known failure: example broken" "example broken # a comment"
run "a listed render that works fails" 1 "example harmless renders now" \
  "$(printf 'example broken\nexample harmless')"
run "a listed option that does not exist fails" 1 "there is no such option" \
  "$(printf 'example broken\nexample removed')"

printf 'broken: false\n' > "$tmp/options/common/broken.yaml"
run "a chart's option overrides the common one" 1 "example broken does not render" ""
rm "$tmp/options/common/broken.yaml" "$tmp/options/example/broken.yaml"

# invalid <description> <values> <expected exit status> <expected output>: checks
# the chart with one option, which renders but may not be valid.
invalid() {
  printf '%s\n' "$2" > "$tmp/options/example/invalid.yaml"
  run "$1" "$3" "$4" ""
}

invalid "a wrong type fails" "number: true" 1 "example/invalid.yaml - ConfigMap example is invalid"
invalid "a duplicated field fails" "duplicate: true" 1 'key "key" already set'
invalid "a valid custom resource succeeds" "entryPoint: services" 0 "Valid: 4, Invalid: 0"
# A route has no such field, so only the IngressRoute schema can reject it.
invalid "an invalid custom resource fails" "entryPoint: notAField" 1 "IngressRoute example is invalid"
rm "$tmp/options/example/invalid.yaml"

# Both kube-linter checks that a privileged container fails.
privileged="$(printf 'example privileged-container\nexample privilege-escalation-container')"

printf 'workload: restricted\n' > "$tmp/options/example/workload.yaml"
run "a secure workload succeeds" 0 "0 errors" ""
run "an exemption from a check that passes fails" 1 "passes the kube-linter check" "" \
  "example privileged-container"

printf 'workload: privileged\n' > "$tmp/options/example/workload.yaml"
run "a privileged container fails" 1 "fails the kube-linter check privileged-container" ""
run "an exempted check succeeds" 0 "0 errors" "" "$privileged"

if [[ $failures -ne 0 ]]; then
  exit 1
fi
