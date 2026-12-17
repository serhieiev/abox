#!/usr/bin/env bash
# Replace only the executable in the pinned local course image.
set -euo pipefail
cd "$(dirname "$0")/.."
base=localhost/lab5-temporal/alwayson:arm64-945b8b66fd3e
image=localhost/lab5-temporal/alwayson:arm64-status
[[ $(podman image inspect "$base" --format '{{.Os}}/{{.Architecture}}') == linux/arm64 ]]
git -C ../alwayson merge-base --is-ancestor 945b8b66fd3ea38a84c0c3aab9d36df320962d36 HEAD
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
(cd ../alwayson && CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -mod=readonly -trimpath -ldflags="-s -w" -o "$tmp/alwayson" ./cmd/alwayson)
cat > "$tmp/Containerfile" <<DOCKER
FROM $base
COPY --chmod=0755 alwayson /usr/local/bin/alwayson
DOCKER
podman build --pull=never --platform linux/arm64 --label "lab5.binary.sha256=$(shasum -a256 "$tmp/alwayson" | cut -d' ' -f1)" -t "$image" "$tmp"
podman run --rm --pull=never --network=none --read-only --cap-drop=ALL --entrypoint /bin/sh "$image" -ec '
  test "$(id -u)" = 65532
  /usr/local/bin/alwayson -h 2>&1 | grep -F "Usage of /usr/local/bin/alwayson:"
'
