#!/bin/bash
# =============================================================================
# Part 01 / P3 — Catch the pause container being born.
#
# Streams containerd's event feed on the worker while a fresh Pod is created,
# then prints the container-create events in order. The FIRST container
# created is the pause image; the app containers come after. kubectl shows
# none of this.
#
# Standalone (re-takeable on camera) and also called by demo.sh.
#   NODE=<worker name>  optional; defaults to the first worker.
# =============================================================================
set -euo pipefail

EP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "$EP_DIR/../_shared/lib.sh"

NS="pause-lab"
NODE="${NODE:-$(pick_worker)}"
NODE_IP="$(node_ip "$NODE")"
LOG=/tmp/pause-events.log

echo -e "${YELLOW}Worker: $NODE ($NODE_IP)${NC}"
kubectl apply -f "$EP_DIR/manifests/namespace.yaml" >/dev/null

# start from a clean slate so the creation events are fresh
kubectl delete pod two-containers -n "$NS" --ignore-not-found --wait=true >/dev/null

echo -e "${YELLOW}Starting containerd's event stream on the node (40s window)...${NC}"
node_bash "$NODE_IP" '
sudo rm -f "$1"
nohup sudo timeout 40 k3s ctr events > "$1" 2>&1 < /dev/null &
sleep 2
echo "event stream running"
' "$LOG"

echo -e "${YELLOW}Creating the Pod (kubectl will only ever show the app containers):${NC}"
sed "s/__WORKER_NODE__/$NODE/" "$EP_DIR/manifests/two-containers.yaml" | kubectl apply -f -
kubectl wait --for=condition=Ready pod/two-containers -n "$NS" --timeout=120s
sleep 5

echo ""
echo -e "${CYAN}--- kubectl's view: two containers, no pause ---${NC}"
kubectl get pod two-containers -n "$NS" -o jsonpath='{range .spec.containers[*]}{.name}{"\t"}{.image}{"\n"}{end}'

echo ""
echo -e "${CYAN}--- containerd's view: container-create events, in order ---${NC}"
echo -e "${YELLOW}(look at the image field: the pause image comes FIRST, then busybox x2)${NC}"
node_bash "$NODE_IP" '
grep -E "/containers/create" "$1" | grep "k8s.io" | cut -c1-260 || echo "(no create events captured: check that k3s ctr works on this node)"
' "$LOG"

echo ""
echo -e "${GREEN}Done. The hidden container is created before yours, every time.${NC}"
