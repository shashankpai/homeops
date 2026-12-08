#!/bin/bash
# =============================================================================
# Part 01 / P6 — One-line snapshot of a Pod's network identity.
#
# Prints: sandbox id, Pod IP, restart count, network-namespace inode, and the
# sandbox "attempt" counter. Run it BEFORE and AFTER each break experiment:
#
#   bash scripts/snapshot.sh BEFORE
#   bash scripts/snapshot.sh AFTER-A
#   bash scripts/snapshot.sh AFTER-B
#
# Used by the guided demo AND by hand (and on camera) so both paths print the
# exact same line.
#   usage: snapshot.sh LABEL [POD]     (POD defaults to "hidden")
#   NODE=<worker name>  optional; defaults to the first worker.
# =============================================================================
set -euo pipefail

EP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "$EP_DIR/../_shared/lib.sh"

NS="pause-lab"
LABEL="${1:?usage: snapshot.sh LABEL [POD]}"
POD="${2:-hidden}"
NODE="${NODE:-$(pick_worker)}"
NODE_IP="$(node_ip "$NODE")"

SB=$(node_bash "$NODE_IP" 'sudo crictl pods --namespace "$1" --name "$2" --state ready -q | head -1' "$NS" "$POD")
IP=$(kubectl get pod "$POD" -n "$NS" -o jsonpath='{.status.podIP}')
RS=$(kubectl get pod "$POD" -n "$NS" -o jsonpath='{.status.containerStatuses[0].restartCount}')
INFO=$(node_bash "$NODE_IP" '
PID=$(sudo crictl inspectp "$1" | jq -r .info.pid)
echo "netns=$(sudo readlink /proc/$PID/ns/net) attempt=$(sudo crictl inspectp "$1" | jq -r .status.metadata.attempt)"
' "$SB")

printf "  %-9s sandbox=%.12s  ip=%-15s restarts=%s  %s\n" "$LABEL" "$SB" "$IP" "$RS" "$INFO"
