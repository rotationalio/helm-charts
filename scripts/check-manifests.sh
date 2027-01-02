#!/usr/bin/env bash
# Renders each chart with its optional settings turned on, one at a time, and
# validates the output against the Kubernetes and custom resource schemas. CI
# otherwise only renders a chart with its ci/all-values.yaml. Install the tools
# first with scripts/install-tools.sh.
#
# Without arguments, checks every chart in charts/ and one generated from each
# scaffold in starters/. Otherwise, checks the given chart directories.
#
# Each chart is rendered with its CI values (if it has any) and then once more
# with each option added. An option is a values file in .github/ci/options/:
# common/<option>.yaml applies to every chart and <chart>/<option>.yaml to one
# chart. A chart that has both gets both, its own last.
#
# A render that is known to fail is listed as "<chart> <option>" in
# .github/ci/known-failures.txt. A listed render that succeeds is also an error,
# so that fixing a defect removes its entry.
#
# CHECK_OPTIONS and CHECK_KNOWN_FAILURES override those two paths, for tests.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
options="${CHECK_OPTIONS:-$root/.github/ci/options}"
known="${CHECK_KNOWN_FAILURES:-$root/.github/ci/known-failures.txt}"
kubeconform="$root/bin/kubeconform"

# The version of the kind cluster that CI installs the charts in.
kubernetes=1.37.0

# Schemas are pinned to commits, so that a check does not change on its own.
kubernetes_schemas=https://raw.githubusercontent.com/yannh/kubernetes-json-schema/d1c4696e4196b30341bd6831f1eaead0585ce936
kubernetes_schemas+='/{{.NormalizedKubernetesVersion}}-standalone{{.StrictSuffix}}/{{.ResourceKind}}{{.KindSuffix}}.json'
# Traefik, cert-manager and Gateway API.
crd_schemas=https://raw.githubusercontent.com/datreeio/CRDs-catalog/30883252474b5f2f5eba6a187d7bdc40da0678da
crd_schemas+='/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

if [[ ! -x "$kubeconform" ]]; then
  echo "bin/kubeconform is missing: run scripts/install-tools.sh" >&2
  exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

charts=("$@")
if [[ $# -eq 0 ]]; then
  charts=("$root"/charts/*/)

  # Scaffolds are not charts, so generate one from each in a copy of the parts
  # of the repository that scripts/create.sh uses.
  mkdir -p "$tmp/repo/charts"
  cp -R "$root/scripts" "$root/starters" "$tmp/repo"
  for starter in "$root"/starters/*/; do
    scaffold="$(basename "$starter")"
    "$tmp/repo/scripts/create.sh" "$scaffold" "check-$scaffold" > /dev/null
    charts+=("$tmp/repo/charts/check-$scaffold")
  done
fi

# known_entries: the "<chart> <option>" pairs, without comments or blank lines.
known_entries() {
  sed -e 's/#.*//' "$known" | awk 'NF { print $1, $2 }'
}

failures=0
renders=0
listed=0
checked=()

fail() {
  echo "FAIL: $1" >&2
  failures=$((failures + 1))
}

for chart in "${charts[@]}"; do
  chart="${chart%/}"
  name="$(basename "$chart")"
  checked+=("$name")

  # Library charts cannot be rendered.
  if grep -q '^type: *library' "$chart/Chart.yaml"; then
    continue
  fi

  if [[ -f "$chart/Chart.lock" ]]; then
    helm dependency build --skip-refresh "$chart" > /dev/null
  fi

  base=()
  if [[ -f "$chart/ci/all-values.yaml" ]]; then
    base=(--values "$chart/ci/all-values.yaml")
  fi

  names="$(
    for file in "$options/common"/*.yaml "$options/$name"/*.yaml; do
      if [[ -f "$file" ]]; then
        basename "$file" .yaml
      fi
    done | sort -u
  )"

  mkdir -p "$tmp/rendered/$name"
  for option in default $names; do
    values=()
    for file in "$options/common/$option.yaml" "$options/$name/$option.yaml"; do
      if [[ -f "$file" ]]; then
        values+=(--values "$file")
      fi
    done

    is_known=false
    if grep -qx -- "$name $option" <<< "$(known_entries)"; then
      is_known=true
    fi

    renders=$((renders + 1))
    output="$tmp/rendered/$name/$option.yaml"
    if helm template test "$chart" --namespace charts-ci \
      ${base[@]+"${base[@]}"} ${values[@]+"${values[@]}"} > "$output" 2> "$tmp/error"; then
      if $is_known; then
        fail "$name $option renders now: remove it from $(basename "$known")"
      fi
    else
      rm "$output"
      if $is_known; then
        listed=$((listed + 1))
        echo "known failure: $name $option"
      else
        fail "$name $option does not render"
        sed 's/^/    /' "$tmp/error" >&2
      fi
    fi
  done

  # An entry for an option that no longer exists would never be removed.
  while read -r option; do
    if [[ "$option" != default ]] && ! grep -qx -- "$option" <<< "$names"; then
      fail "$(basename "$known") lists $name $option, but there is no such option"
    fi
  done < <(known_entries | awk -v chart="$name" '$1 == chart { print $2 }')
done

# Likewise for an entry whose chart is gone. Only a run of every chart can tell.
if [[ $# -eq 0 ]]; then
  while read -r name; do
    if [[ " ${checked[*]} " != *" $name "* ]]; then
      fail "$(basename "$known") lists $name, but there is no such chart"
    fi
  done < <(known_entries | awk '{ print $1 }' | sort -u)
fi

# Validate everything that rendered, in one run so that each schema is only
# downloaded once. -strict also rejects unknown and duplicated fields.
if ! (cd "$tmp/rendered" && "$kubeconform" -strict -summary \
  -kubernetes-version "$kubernetes" \
  -schema-location "$kubernetes_schemas" \
  -schema-location "$crd_schemas" \
  .); then
  fail "some manifests are not valid: the files above are <chart>/<option>.yaml"
fi

echo "rendered $renders combinations: $listed known failures, $failures errors"
if [[ $failures -ne 0 ]]; then
  exit 1
fi
