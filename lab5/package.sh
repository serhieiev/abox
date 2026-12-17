#!/usr/bin/env bash
# Package the chart with the Lab 5 registry address. No credentials in the chart.
set -euo pipefail
export ASDF_HELM_VERSION=${ASDF_HELM_VERSION:-3.17.4}
ref=${1:?expected a local digest-pinned image}
[[ $ref =~ ^10[.][0-9]+[.][0-9]+[.][0-9]+:5000/lab5/alwayson@sha256:[0-9a-f]{64}$ ]]
out=$(cd "${2:?expected destination directory}" && pwd)
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R alwayson/chart "$tmp/chart"
yq eval-all '. as $item ireduce ({}; . * $item)' alwayson/chart/values.yaml lab5/values.yaml > "$tmp/chart/values.yaml"
REPO="${ref%@*}" DIGEST="${ref#*@}" yq -i '.image.repository = strenv(REPO) | .image.digest = strenv(DIGEST)' "$tmp/chart/values.yaml"
helm lint "$tmp/chart"
helm package --version 0.13.2-lab5.1 "$tmp/chart" --destination "$out"
