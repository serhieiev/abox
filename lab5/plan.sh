#!/usr/bin/env bash
# Preview a fresh bootstrap only. This command never applies the plan.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
export KIND_EXPERIMENTAL_PROVIDER=podman
export KUBECONFIG="$HOME/.kube/abox/kind-lab5-temporal"
export TF_DATA_DIR="$PWD/bootstrap/.terraform" TF_WORKSPACE=default
if [[ -e "$KUBECONFIG" || -e bootstrap/terraform.tfstate ]]; then
  echo "Found Lab 5 kubeconfig or state. Review the existing installation first." >&2
  exit 1
fi
tofu -chdir=bootstrap init -input=false -lockfile=readonly
tofu -chdir=bootstrap validate
tofu -chdir=bootstrap plan -refresh=false -input=false \
  -var=cluster_name=lab5-temporal -var="kubeconfig_path=$KUBECONFIG" \
  -var=lab5_arm64=true -var=releases_artifact=releases-temporal-demo \
  -var=releases_version=1.9.1 '-var=releases_filter=^1[.]9[.]1$' \
  -out=.terraform/lab5.tfplan
shasum -a 256 bootstrap/.terraform/lab5.tfplan
