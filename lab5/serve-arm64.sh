#!/usr/bin/env bash
# One-time seed for kind-lab5-temporal. Only the read-only registry gets a Service.
set -euo pipefail
k() { kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal -n alwayson "$@"; }
image=localhost/lab5-temporal/alwayson:arm64-945b8b66fd3e
# --max <PVC UID> adds the new image without replacing the read-only Service or chart.
upgrade=false
if [[ ${1:-} == --max ]]; then
  [[ $# == 2 && -n $2 ]]
  upgrade=true
  image=localhost/lab5-temporal/alwayson:arm64-status
  shift
fi
registry=docker.io/library/registry:2.8.3@sha256:a3d8aaa63ed8681a604f1dea0aa03f100d5895b6a58ace528858a7b332415373
name=lab5-arm64-registry
cd "$(dirname "$0")/.."
export ASDF_HELM_VERSION=${ASDF_HELM_VERSION:-3.17.4}
[[ $(k get node lab5-temporal-worker -o jsonpath='{.status.nodeInfo.architecture}') == arm64 ]]
[[ $(podman image inspect "$image" --format '{{.Os}}/{{.Architecture}}') == linux/arm64 ]]
tmp=$(mktemp -d)
trap 'if [[ -n ${pf:-} ]]; then kill "$pf" 2>/dev/null || true; fi; rm -rf "$tmp"' EXIT
podman save -o "$tmp/image.tar" --format oci-archive "$image"
src="oci-archive:$tmp/image.tar"
digest="sha256:$(skopeo inspect --raw "$src" | shasum -a 256 | cut -d' ' -f1)"
[[ $(skopeo inspect --raw "$src" | jq -r .config.digest) == "sha256:$(podman image inspect "$image" --format '{{.Id}}')" ]]
echo "OCI manifest $digest"

registry_pod() {
  local role=$1 addr=$2 readonly=$3
  cat <<YAML
apiVersion: v1
kind: Pod
metadata:
  name: $name-$role
  labels: {app: $name, role: $role}
spec:
  automountServiceAccountToken: false
  securityContext:
    runAsNonRoot: true
    runAsUser: 65532
    fsGroup: 65532
    seccompProfile: {type: RuntimeDefault}
  containers:
  - name: registry
    image: $registry
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      capabilities: {drop: ["ALL"]}
    command: [/bin/sh, -ec]
    args:
    - |
      cat > /tmp/registry.yml <<'EOF'
      version: 0.1
      storage:
        filesystem:
          rootdirectory: /var/lib/registry
        maintenance:
          readonly:
            enabled: $readonly
          uploadpurging:
            enabled: false
      http:
        addr: "$addr:5000"
      EOF
      exec /bin/registry serve /tmp/registry.yml
    readinessProbe:
      exec:
        command: [wget, -q, -O, /dev/null, "http://127.0.0.1:5000/v2/"]
      periodSeconds: 2
    volumeMounts:
    - {name: tmp, mountPath: /tmp}
    - {name: data, mountPath: /var/lib/registry, readOnly: $readonly}
  volumes:
  - {name: tmp, emptyDir: {}}
  - name: data
    persistentVolumeClaim: {claimName: $name}
YAML
}
if [[ -n ${1:-} ]]; then
  # Resume after an interrupted seed, only with the verified claim identifier.
  [[ $(k get pvc "$name" -o jsonpath='{.metadata.uid}') == "$1" ]]
else
  k create -f - <<YAML
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: $name}
spec:
  storageClassName: standard
  accessModes: [ReadWriteOnce]
  resources: {requests: {storage: 1Gi}}
YAML
fi
registry_pod seed 127.0.0.1 false | k create -f -
k wait --for=condition=Ready pod/$name-seed --timeout=150s
kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal -n alwayson \
  port-forward --address=127.0.0.1 pod/$name-seed :5000 >"$tmp/forward" &
pf=$!
for i in {1..50}; do
  port=$(sed -nE 's/^Forwarding from 127.0.0.1:([0-9]+) .*/\1/p' "$tmp/forward")
  [[ -n $port ]] && break
  sleep .2
done
[[ -n $port ]]
dest="docker://127.0.0.1:$port/lab5/alwayson:${image##*:}"
skopeo copy --preserve-digests --dest-no-creds --dest-tls-verify=false "$src" "$dest"
[[ "sha256:$(skopeo inspect --no-creds --tls-verify=false --raw "$dest" | shasum -a 256 | cut -d' ' -f1)" == "$digest" ]]
# Allocate the read-only Service before packaging the chart with its image digest.
if ! k get service "$name" >/dev/null 2>&1; then
k create -f - <<YAML
apiVersion: v1
kind: Service
metadata: {name: $name}
spec:
  selector: {app: $name, role: read}
  type: ClusterIP
  ports: [{port: 5000, targetPort: 5000}]
YAML
fi
ip=$(k get service "$name" -o json | jq -er --arg n "$name" '
  select(.spec.type=="ClusterIP" and .spec.selector=={app:$n,role:"read"}) | .spec.clusterIP')
[[ $ip =~ ^10[.][0-9]+[.][0-9]+[.][0-9]+$ ]]
ref="$ip:5000/lab5/alwayson@$digest"
if ! $upgrade; then
  bash lab5/package.sh "$ref" "$tmp"
  helm push "$tmp/alwayson-0.13.2-lab5.1.tgz" "oci://127.0.0.1:$port/lab5/charts" --plain-http
fi
kill "$pf"
wait "$pf" 2>/dev/null || true
unset pf
k delete pod "$name-seed" --wait=true
if ! $upgrade; then registry_pod read 0.0.0.0 true | k create -f -; fi
k wait --for=condition=Ready pod/$name-read --timeout=120s
if $upgrade; then exec_mode=--cache-only; else exec_mode=--bootstrap; fi
bash lab5/finish-registry.sh "$digest" "$exec_mode"
