#!/usr/bin/env bash
# Local build only. No registry push, kind import, or cluster mutation.
set -euo pipefail
cd "$(dirname "$0")/.."
revision=945b8b66fd3ea38a84c0c3aab9d36df320962d36
image=localhost/lab5-temporal/alwayson:arm64-945b8b66fd3e
[[ $(podman info --format '{{.Host.OS}}/{{.Host.Arch}}') == linux/arm64 ]]
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone --quiet --single-branch -b feat/temporal-demo --no-tags --no-checkout \
  https://github.com/triageagent-dev/alwayson.git "$tmp/src"
mkdir "$tmp/alwayson"
git -C "$tmp/src" archive "$revision" | tar -xf - -C "$tmp/alwayson"
podman build --platform linux/arm64 \
  --build-arg BUILDPLATFORM=linux/arm64 --build-arg TARGETOS=linux --build-arg TARGETARCH=arm64 \
  --build-context "alwayson=$tmp/alwayson" \
  --label "org.opencontainers.image.revision=$revision" \
  --label org.opencontainers.image.source=https://github.com/triageagent-dev/alwayson \
  -t "$image" alwayson/image
podman image inspect "$image" --format '{{.Os}}/{{.Architecture}} {{.Id}} {{.Digest}}'

[[ $(podman image inspect "$image" --format '{{.Os}}/{{.Architecture}}') == linux/arm64 ]]
opts=(--rm --pull=never --network=none --read-only --cap-drop=ALL --security-opt=no-new-privileges)
podman run "${opts[@]}" --entrypoint /bin/sh "$image" -ec '
  test "$(id -u)" = 65532
  test -x /entrypoint.sh
  test -s /etc/ssl/certs/ca-certificates.crt
  test -r /etc/alwayson/k8s-mcp.toml
  for bin in /bin/sh /usr/local/bin/alwayson /usr/local/bin/ax /usr/local/bin/github-mcp-server /usr/local/bin/kubernetes-mcp-server; do
    test -x "$bin"
    # ELF e_machine is EM_AARCH64 (183), little-endian.
    test "$(od -An -tx1 -j18 -N2 "$bin" | tr -d "[:space:]")" = b700
    echo "$bin: AArch64"
  done
  ax help >/dev/null 2>&1
  github-mcp-server --help >/dev/null
  kubernetes-mcp-server --help >/dev/null
'
# Exercise the real entrypoint, including the AX path that writes to /tmp.
podman run "${opts[@]}" --env KUBE_TOKEN=offline-test --env KUBE_CA_DATA=dGVzdA== \
  "$image" -h 2>&1 | grep -F 'Usage of /usr/local/bin/alwayson:'
echo 'PASS: native ARM64 binaries and AX entrypoint (offline help only)'
