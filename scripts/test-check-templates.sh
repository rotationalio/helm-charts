#!/usr/bin/env bash
# Tests scripts/check-templates.sh: a deliberate error in a suite must fail it.
set -euo pipefail

check="$(cd "$(dirname "$0")" && pwd)/check-templates.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

failures=0

# run <description> <expected exit status> <assertion>: checks a chart whose only
# suite makes the assertion about its ConfigMap.
run() {
  local chart="$tmp/chart" status=0
  rm -rf "$chart"
  mkdir -p "$chart/templates" "$chart/tests"
  printf 'apiVersion: v2\nname: example\nversion: 0.1.0\n' > "$chart/Chart.yaml"
  printf 'apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: example\n' \
    > "$chart/templates/configmap.yaml"
  cat > "$chart/tests/configmap_test.yaml" <<SUITE
suite: example
templates: [templates/configmap.yaml]
tests:
  - it: checks the ConfigMap
    asserts:
      - $3
SUITE

  "$check" "$chart" > "$tmp/output" 2>&1 || status=$?
  if [[ $status -ne $2 ]]; then
    echo "FAIL: $1: expected exit status $2, got $status" >&2
    cat "$tmp/output" >&2
    failures=$((failures + 1))
  else
    echo "ok: $1"
  fi
}

run "a passing suite succeeds" 0 "isKind: {of: ConfigMap}"
run "a failing assertion fails" 1 "isKind: {of: Secret}"
run "a misspelled assertion fails" 1 "isKnd: {of: ConfigMap}"

if [[ $failures -ne 0 ]]; then
  exit 1
fi
