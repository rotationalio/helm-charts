#!/usr/bin/env bash
# Tests scripts/check-dependencies.sh against small charts in a temporary directory.
set -euo pipefail

check="$(cd "$(dirname "$0")" && pwd)/check-dependencies.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp:?}"' EXIT
failed=0

# chart <name> [<dependency> <repository> <version>]... writes a chart.
chart() {
  local dir="$tmp/$1"
  mkdir "$dir"
  printf 'apiVersion: v2\nname: %s\nversion: 0.1.0\n' "$1" > "$dir/Chart.yaml"
  shift
  if [[ $# -gt 0 ]]; then
    echo "dependencies:" >> "$dir/Chart.yaml"
  fi
  while [[ $# -gt 0 ]]; do
    # The condition and tags check that other keys and nested lists are skipped.
    printf '  - name: %s\n    condition: %s.enabled\n    tags:\n      - extra\n    repository: "%s"\n    version: "%s"\n' \
      "$1" "$1" "$2" "$3" >> "$dir/Chart.yaml"
    shift 3
  done
}

# expect <pass|fail> <name> [<message>] runs the check on a chart.
expect() {
  local want="$1" name="$2" message="${3:-}" output got=pass
  output="$("$check" "$tmp/$name" 2>&1)" || got=fail
  if [[ "$got" != "$want" || "$output" != *"$message"* ]]; then
    echo "FAIL $name: want $want with '$message', got $got: $output" >&2
    failed=1
  else
    echo "ok $name"
  fi
}

repo=https://helm.rotational.dev

chart no-dependencies
expect pass no-dependencies

chart exact one "$repo" 1.0.0 two "$repo" 2.1.3-rc.1
expect pass exact

chart tilde one "$repo" '~1.0'
expect fail tilde "not '~1.0'"

chart caret-or one "$repo" '^1.0.0 || ^2.0.0'
expect fail caret-or "not '^1.0.0 || ^2.0.0'"

chart wildcard one "$repo" 1.x
expect fail wildcard "not '1.x'"

chart partial one "$repo" 1.0
expect fail partial "not '1.0'"

chart hyphen-range one "$repo" '1.0.0 - 2.0.0'
expect fail hyphen-range "not '1.0.0 - 2.0.0'"

chart local-path one file://../one 1.0.0
expect fail local-path "not 'file://../one'"

chart other-repository one https://charts.example.com 1.0.0
expect fail other-repository "not 'https://charts.example.com'"

chart second-is-bad one "$repo" 1.0.0 two "$repo" '~2.0' three "$repo" 3.0.0
expect fail second-is-bad "dependency two must have an exact version"

expect fail missing-chart

exit $failed
