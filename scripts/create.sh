#!/usr/bin/env bash
# Creates charts/<name> from a scaffold in starters/, "deployment" by default.
#
# `helm create -p` alone is not enough: it writes its own Chart.yaml and replaces
# <CHARTNAME> only in the templates and values.yaml.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"

usage() {
  echo "usage: scripts/create.sh [scaffold] <name>" >&2
  echo "  name: lowercase letters, digits and hyphens" >&2
  echo "  scaffold (default: deployment), one of:" >&2
  for dir in "$root"/starters/*/; do
    echo "    $(basename "$dir")" >&2
  done
  exit 1
}

case $# in
  1) scaffold=deployment name="$1" ;;
  2) scaffold="$1" name="$2" ;;
  *) usage ;;
esac

if [[ ${#name} -gt 63 || ! "$name" =~ ^[a-z]([-a-z0-9]*[a-z0-9])?$ ]]; then
  usage
fi

starter="$root/starters/$scaffold"
if [[ ! "$scaffold" =~ ^[a-z0-9-]+$ || ! -d "$starter" ]]; then
  echo "unknown scaffold: $scaffold" >&2
  usage
fi

chart="$root/charts/$name"
if [[ -e "$chart" ]]; then
  echo "charts/$name already exists" >&2
  exit 1
fi

helm create --starter "$starter" "$chart"
cp "$starter/Chart.yaml" "$chart/Chart.yaml"

grep -rl '<CHARTNAME>' "$chart" | while read -r file; do
  sed "s/<CHARTNAME>/$name/g" "$file" > "$file.tmp"
  mv "$file.tmp" "$file"
done

helm dependency update --skip-refresh "$chart"
