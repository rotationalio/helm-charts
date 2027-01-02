#!/usr/bin/env bash
# Checks that every chart dependency has an exact version from the published
# Rotational repository, so that a chart changes only when its pin is updated.
#
# Checks the chart directories given, or else every chart and scaffold.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
repository=https://helm.rotational.dev
# A single semantic version: no operators, wildcards or missing parts.
exact='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$'

# Prints name|repository|version for each dependency in the output of
# `helm show chart`. The version is last because a range can contain "|".
list_dependencies() {
  awk '
    function flush() {
      if (item) print dep["name"] "|" dep["repository"] "|" dep["version"]
      item = 0
      split("", dep)
    }
    /^dependencies:/ { in_deps = 1; next }
    in_deps && /^[^ -]/ { flush(); in_deps = 0 }
    !in_deps { next }
    /^- / { flush(); item = 1 }
    /^[- ] (name|repository|version): / {
      line = substr($0, 3)
      key = substr(line, 1, index(line, ":") - 1)
      value = substr(line, index(line, ":") + 2)
      gsub(/^["\047]|["\047]$/, "", value)
      dep[key] = value
    }
    END { flush() }
  '
}

if [[ $# -eq 0 ]]; then
  set -- "$root"/charts/*/ "$root"/starters/*/
fi

failed=0
for chart in "$@"; do
  chart="${chart%/}"
  metadata="$(helm show chart "$chart")"

  while IFS='|' read -r name repo version; do
    if [[ "$repo" != "$repository" ]]; then
      echo "${chart#"$root"/}: dependency $name must use repository $repository, not '$repo'" >&2
      failed=1
    fi
    if [[ ! "$version" =~ $exact ]]; then
      echo "${chart#"$root"/}: dependency $name must have an exact version, not '$version'" >&2
      failed=1
    fi
  done < <(list_dependencies <<< "$metadata")
done

exit $failed
