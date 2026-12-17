#!/usr/bin/env bash
set -euo pipefail
umask 077

action=${1:?expected bootstrap or deploy}
cluster=${2:?expected a kind cluster name}
export KIND_EXPERIMENTAL_PROVIDER=podman
export KUBECONFIG="$HOME/.kube/abox/kind-$cluster"

podman info >/dev/null

check_context() {
  if [[ "$(kubectl config current-context)" != "kind-$cluster" ]]; then
    echo "Expected context kind-$cluster in $KUBECONFIG" >&2
    exit 1
  fi
}

case "$action" in
  bootstrap)
    # tehcyx/kind uses kind's Go library. Only the CLI honors
    # KIND_EXPERIMENTAL_PROVIDER; the library probes these clients first.
    for engine in docker nerdctl finch; do
      case "$("$engine" -v 2>/dev/null || true)" in
        "Docker version"*|"nerdctl version"*|"finch version"*)
          echo "The OpenTofu kind provider detects $engine before Podman. Use a Podman-only PATH for bootstrap." >&2
          exit 1
          ;;
      esac
    done
    mkdir -p "$(dirname "$KUBECONFIG")"
    tofu -chdir=bootstrap init
    tofu -chdir=bootstrap apply -var="cluster_name=$cluster" -var="kubeconfig_path=$KUBECONFIG"
    check_context
    bash scripts/seed.sh
    ;;
  deploy)
    check_context
    src=${3:?expected alwayson source directory or Git URL}
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    if [[ ! -d "$src" ]]; then
      # Podman's additional build context is a directory on the Mac.
      git init -q "$tmp/src"
      url=${src%%#*}
      ref=HEAD
      if [[ "$src" == *'#'* ]]; then ref=${src#*#}; fi
      git -C "$tmp/src" fetch -q --depth=1 "$url" "$ref"
      git -C "$tmp/src" checkout -q --detach FETCH_HEAD
      src="$tmp/src"
    fi
    image=docker.io/library/alwayson-incluster:dev
    podman build --build-context "alwayson=$src" -t "$image" alwayson/image
    podman save --format docker-archive -o "$tmp/alwayson.tar" "$image"
    kind load image-archive "$tmp/alwayson.tar" --name "$cluster"
    kubectl --context="kind-$cluster" apply -k alwayson/standalone
    kubectl --context="kind-$cluster" -n alwayson rollout restart deployment/alwayson
    kubectl --context="kind-$cluster" -n alwayson rollout status deployment/alwayson --timeout=3m
    ;;
  *) echo "Unknown Podman action: $action" >&2; exit 2 ;;
esac
