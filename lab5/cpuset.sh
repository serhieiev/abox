#!/usr/bin/env bash
# Lab 5 only. Run with bash on the Mac. The default is read-only.
set -euo pipefail
mode=${1:---check}
case "$mode" in
  --check|--apply) ;;
  *) echo "Use --check or --apply" >&2; exit 2 ;;
esac
machine=podman-machine-default
nodes=(lab5-temporal-control-plane lab5-temporal-worker lab5-temporal-worker2)
fail() { echo "$*" >&2; exit 1; }
[[ $(podman info --format '{{.Host.Security.Rootless}} {{.Host.CgroupsVersion}} {{.Host.CgroupManager}}') == 'true v2 systemd' ]] ||
  fail "Expected rootless Podman with cgroup v2 and systemd."
if [[ $mode == --apply ]]; then
  running=$(podman ps --format '{{.Names}}' | LC_ALL=C sort)
  [[ $running == "$(printf '%s\n' "${nodes[@]}")" ]] ||
    fail "Expected only the three Lab 5 containers running. No change made."
fi

pods=$(kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal \
  -n default get pods -l ate.dev/worker-pool=ax-pool -o json)
targets=()
if [[ ${2:-} == --include-kagent ]]; then
  kagent_node=$(kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal \
    -n kagent get pods -l ate.dev/worker-pool=kagent-default -o json |
    jq -er '[.items[] | select(.metadata.deletionTimestamp==null) | .spec.nodeName] | select(length==1) | .[0]')
  [[ $kagent_node == lab5-temporal-worker || $kagent_node == lab5-temporal-worker2 ]] || fail "Inspect kagent placement."
fi
for node in "${nodes[@]}"; do
  id=$(podman inspect "$node" | jq -er '.[0] | select(.State.Running and
    .Config.Labels["io.x-k8s.kind.cluster"]=="lab5-temporal") | .Id')
  [[ $id =~ ^[0-9a-f]{64}$ ]] || fail "Invalid Podman ID for $node."
  targets+=("$node:$id:none:burstable")
  if [[ $node == lab5-temporal-worker* ]]; then
    workers=$(jq -er --arg node "$node" '[.items[] |
      select(.spec.nodeName==$node and .metadata.deletionTimestamp==null and .status.qosClass=="Burstable") |
      .status.containerStatuses[] | select(.name=="worker" and .ready) |
      .containerID | select(startswith("containerd://")) | sub("^containerd://";"")] |
      select(length>0) | .[]' <<< "$pods") || fail "No ready AX worker on $node."
    while read -r worker; do
      [[ $worker =~ ^[0-9a-f]{64}$ ]] || fail "Invalid AX worker container ID."
      targets+=("$node:$id:$worker:burstable")
    done <<< "$workers"
  fi
  if [[ ${2:-} == --include-kagent && $node == "${kagent_node:-}" ]]; then
    # AX also placed a default-atespace Task on this BestEffort worker.
    extra=$(kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal \
      -n kagent get pods -l ate.dev/worker-pool=kagent-default -o json |
      jq -er --arg node "$node" '[.items[] |
        select(.spec.nodeName==$node and .metadata.deletionTimestamp==null and .status.qosClass=="BestEffort") |
        .status.containerStatuses[] | select(.name=="worker" and .ready) |
        .containerID | select(startswith("containerd://")) | sub("^containerd://";"")] |
        select(length==1) | .[0]') || fail "Recheck the kagent worker placement and QoS."
    [[ $extra =~ ^[0-9a-f]{64}$ ]] || fail "Invalid kagent worker container ID."
    targets+=("$node:$id:$extra:besteffort")
  fi
done

expected=$(kubectl --kubeconfig="$HOME/.kube/abox/kind-lab5-temporal" --context=kind-lab5-temporal \
  -n default get workerpools.ate.dev ax-pool -o jsonpath='{.spec.replicas}')
[[ $(printf '%s\n' "${targets[@]}" | grep -cE ':[a-f0-9]{64}:burstable$') == "$expected" ]] || fail "Wait for all $expected AX workers."
# The only arguments sent to the VM are fixed names and validated hex IDs.
podman machine ssh "$machine" "bash -s -- $mode ${targets[*]}" <<'VM'
set -euo pipefail
mode=$1
shift
uid=$(id -u)
[[ $uid == 501 ]] || { echo "Expected the observed Podman VM user 501." >&2; exit 1; }
root=/sys/fs/cgroup
unit=user@$uid.service
base=$root/user.slice/user-$uid.slice/$unit
parent=$base/user.slice
[[ $(systemctl show "$unit" -p ControlGroup --value) == "${base#$root}" ]]
grep -qw cpuset "$root/cgroup.subtree_control"
paths=("$base" "$parent")
leaves=()
for target in "$@"; do
  IFS=: read -r node id worker class <<< "$target"
  scope=$parent/libpod-$id.scope
  kube=$scope/container/kubelet.slice
  pods=$kube/kubelet-kubepods.slice
  qos=$pods/kubelet-kubepods-$class.slice
  paths+=("$scope" "$scope/container" "$kube" "$pods" "$qos")
  if [[ $worker != none ]]; then
    containers=("$qos"/*pod*.slice/cri-containerd-"$worker".scope)
    [[ ${#containers[@]} == 1 && -d ${containers[0]}/worker ]] || exit 1
    paths+=("${containers[0]%/*}" "${containers[0]}")
    leaves+=("${containers[0]}/worker")
  fi
  echo "$node -> libpod-${id:0:12} -> ${worker:0:12}"
done
for p in "${paths[@]}"; do
  [[ -d $p && $(cat "$p/cgroup.type") == domain && $(wc -l < "$p/cgroup.procs") == 0 ]] ||
    { echo "Expected empty domain parent: $p" >&2; exit 1; }
done
controllers=$(systemctl show "$unit" -p DelegateControllers --value)
echo "$unit DelegateControllers=$controllers"
if [[ $mode == --apply && " $controllers " != *" cpuset "* ]]; then
  [[ $controllers == 'cpu io memory pids' ]] || { echo "Unexpected delegation." >&2; exit 1; }
  d=/run/systemd/system/$unit.d
  file=$d/90-lab5-temporal-cpuset.conf
  [[ ! -e $file && ! -L $file ]] || { echo "Inspect existing $file" >&2; exit 1; }
  sudo -n mkdir -p "$d"
  printf '%s\n' '[Service]' 'Delegate=cpu cpuset io memory pids' | sudo -n tee "$file" >/dev/null
  sudo -n systemctl daemon-reload
fi
failed=0
for p in "$root/user.slice" "$root/user.slice/user-$uid.slice" "${paths[@]}"; do
  if [[ $mode == --apply && ( $p == "$base" || $p == "$base/"* ) ]] &&
      ! grep -qw cpuset "$p/cgroup.subtree_control"; then
    grep -qw cpuset "$p/cgroup.controllers"
    printf '+cpuset\n' > "$p/cgroup.subtree_control"
  fi
  if ! grep -qw cpuset "$p/cgroup.subtree_control"; then
    echo "Missing at $p: available=$(cat "$p/cgroup.controllers") enabled=$(cat "$p/cgroup.subtree_control")"
    failed=1
  fi
done
for p in "${leaves[@]}"; do
  if grep -qw cpuset "$p/cgroup.controllers" && [[ -f $p/cpuset.cpus.effective ]]; then
    echo "AX worker CPUs=$(cat "$p/cpuset.cpus.effective") NUMA nodes=$(cat "$p/cpuset.mems.effective")"
  else
    echo "AX worker lacks cpuset" >&2
    failed=1
  fi
done
if [[ $failed == 0 ]]; then echo "PASS: cpuset delegated through ${#leaves[@]} checked workers"; fi
exit "$failed"
VM
