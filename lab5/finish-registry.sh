#!/usr/bin/env bash
# Resume safely after the reader Pod comes up, even if kube-proxy was still syncing.
set -euo pipefail
name=lab5-arm64-registry
digest=${1:?expected verified OCI digest}
[[ $digest =~ ^sha256:[a-f0-9]{64}$ ]]
k() { kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal -n alwayson "$@"; }
ip=$(k get service "$name" -o json | jq -er --arg n "$name" '
  select(.spec.type=="ClusterIP" and .spec.selector=={app:$n,role:"read"}) | .spec.clusterIP')
[[ $ip =~ ^10[.][0-9]+[.][0-9]+[.][0-9]+$ ]]
ref="$ip:5000/lab5/alwayson@$digest"
# Kubernetes uses the nodes' containerd cache. AX fetches independently.
for node in lab5-temporal-worker lab5-temporal-worker2; do
  [[ $(podman inspect "$node" | jq -r '.[0].Config.Labels["io.x-k8s.kind.cluster"]') == lab5-temporal ]]
  for attempt in {1..20}; do
    if podman exec "$node" curl -fsS --max-time 2 "http://$ip:5000/v2/" >/dev/null; then break; fi
    sleep 2
  done
  podman exec "$node" ctr -n k8s.io images pull --local --plain-http --platform linux/arm64 "$ref" >/dev/null
  podman exec "$node" crictl inspecti "$ref" | jq -e --arg ref "$ref" '
    (.status.repoDigests | index($ref)) != null and .info.imageSpec.architecture=="arm64"'
done
if [[ ${2:-} == --cache-only ]]; then echo "$ref"; exit 0; fi
# Allow Flux to start the release only once the image is in both node caches.
kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal -n flux-system create -f - <<YAML
apiVersion: source.toolkit.fluxcd.io/v1
kind: HelmRepository
metadata: {name: lab5-charts, namespace: flux-system}
spec:
  type: oci
  insecure: true
  interval: 1h
  url: oci://$name.alwayson.svc.cluster.local:5000/lab5/charts
YAML
echo "$ref"
