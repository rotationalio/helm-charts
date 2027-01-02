#!/usr/bin/env bash
# Runs the helm-unittest suites of the given charts, or of every chart that has a
# tests/ directory. Install the tool first with scripts/install-tools.sh.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
unittest="$root/bin/helm-unittest"

if [[ ! -x "$unittest" ]]; then
  echo "bin/helm-unittest is missing: run scripts/install-tools.sh" >&2
  exit 1
fi

charts=("$@")
if [[ $# -eq 0 ]]; then
  for tests in "$root"/charts/*/tests; do
    if [[ -d "$tests" ]]; then
      charts+=("$(dirname "$tests")")
    fi
  done
fi

if [[ ${#charts[@]} -eq 0 ]]; then
  echo "no chart has a tests/ directory" >&2
  exit 1
fi

for chart in "${charts[@]}"; do
  if [[ -f "$chart/Chart.lock" ]]; then
    helm dependency build --skip-refresh "$chart" > /dev/null
  fi
done

"$unittest" --strict "${charts[@]}"
