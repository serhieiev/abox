#!/usr/bin/env bash
# Lab 5 equivalent of scripts/ui.sh with per-lab forwards and AX wrapper.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
export KUBECONFIG="$HOME/.kube/abox/kind-lab5-temporal"
ctx=kind-lab5-temporal
[[ $(kubectl config current-context) == "$ctx" ]]
kubectl --context "$ctx" get node lab5-temporal-control-plane -o name
dir="$PWD/bootstrap/.terraform/lab5-ui"
mkdir -p "$dir"
cat > "$dir/ax-lab5" <<'WRAPPER'
#!/bin/sh
export KUBECONFIG="$HOME/.kube/abox/kind-lab5-temporal"
case " $* " in
  *" --help "*) ;;
  *" local status "*) exec "$HOME/.ax/bin/ax" "$@" --name lab5-temporal ;;
  *" local start "*|*" local stop "*|*" local delete "*) exit 1 ;;
esac
exec "$HOME/.ax/bin/ax" "$@"
WRAPPER
chmod 700 "$dir/ax-lab5"
start() {
  local port=$1 path=$2
  shift 2
  if [[ -s "$dir/$port.pid" ]] && kill -0 "$(cat "$dir/$port.pid")" 2>/dev/null &&
    ps -p "$(cat "$dir/$port.pid")" -o command= | grep -q 'lab5-temporal\|ax-lab5'; then
    echo "$port already started"
  else
    if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null; then
      echo "Port $port occupied, leaving its process alone" >&2
      return 1
    fi
    nohup "$@" >"$dir/$port.log" 2>&1 </dev/null &
    echo "$!" >"$dir/$port.pid"
  fi
  for i in {1..20}; do
    if curl --max-time 2 -fsS "http://127.0.0.1:$port$path" -o /dev/null 2>/dev/null; then
      echo "Ready 127.0.0.1:$port$path"
      return
    fi
    sleep .5
  done
  echo "Check $dir/$port.log" >&2
  return 1
}
forward() {
  start "$1" "$5" kubectl --context "$ctx" -n "$2" port-forward --address=127.0.0.1 "svc/$3" "$1:$4"
}
forward 8233 temporal temporal 8233 /
forward 6167 matrix matrix 6167 /_matrix/client/versions
forward 8008 matrix cinny 80 /
forward 8001 ego ego 8001 /
forward 8090 alwayson alwayson 8090 /
start 8080 /healthz "$HOME/.ax/bin/ax-studio" --no-open --port 8080 --ax-bin "$dir/ax-lab5"
# In a managed terminal the process group ends with the foreground command.
# Keep this single session open and reconnect the leader after a rollout.
if [[ ${1:-} == --stay ]]; then
  while sleep 3; do
    if ! kill -0 "$(cat "$dir/8090.pid")" 2>/dev/null; then
      forward 8090 alwayson alwayson 8090 / || true
    fi
  done
fi
