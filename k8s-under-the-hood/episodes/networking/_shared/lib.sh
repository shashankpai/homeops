#!/bin/bash
# Shared helpers for the Networking Arc scripts. SOURCE this file; don't run it.
#
#   source "$EP_DIR/../_shared/lib.sh"
#
# Provides: colors, banner/wait_enter, kubeconfig default, worker discovery,
# an SSH-to-node wrapper (node_bash), a namespace guard for destructive
# sandbox operations, and a small Prometheus query helper.

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

SHARED_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# episodes/networking/_shared -> repo root is three levels up
REPO_ROOT="$(cd "$SHARED_DIR/../../.." && pwd)"
LAB_SSH_KEY="${LAB_SSH_KEY:-$REPO_ROOT/lab/ssh/id_rsa}"
PROM_URL="${PROM_URL:-http://192.168.1.81:30900}"

if [ -z "${KUBECONFIG:-}" ]; then
    export KUBECONFIG="$HOME/.kube/config-k8suth"
fi

wait_enter() { echo -e "\n${YELLOW}>>> $1 (press Enter to continue)${NC}"; read -r; }

banner() {
    echo -e "\n${CYAN}===================================================================${NC}"
    echo -e "${CYAN}  $1${NC}"
    echo -e "${CYAN}===================================================================${NC}"
}

# First worker node (anything that isn't the control plane). Node names are
# IPs in this lab, but node_ip resolves the InternalIP anyway.
pick_worker() {
    kubectl get nodes -l '!node-role.kubernetes.io/control-plane' \
        -o jsonpath='{.items[0].metadata.name}'
}

node_ip() {
    kubectl get node "$1" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' \
        | tr ' ' '\n' | grep -m1 -E '^[0-9]+(\.[0-9]+){3}$'
}

# node_bash NODE_IP 'script using $1 $2 ...' arg1 arg2 ...
# Runs the script on the node over SSH with the args as positional params.
node_bash() {
    local host="$1" script="$2"
    shift 2
    ssh -i "$LAB_SSH_KEY" -o StrictHostKeyChecking=no -o ConnectTimeout=8 \
        "ubuntu@$host" bash -s -- "$@" <<<"$script"
}

# guard_namespace NODE_IP SANDBOX_ID EXPECTED_NAMESPACE
# Refuses (returns 1) unless the sandbox belongs to the expected namespace.
# Every destructive sandbox operation in the series goes through this.
guard_namespace() {
    local host="$1" sb="$2" want="$3" got
    got=$(node_bash "$host" 'sudo crictl inspectp "$1" | jq -r .status.metadata.namespace' "$sb")
    if [ "$got" != "$want" ]; then
        echo -e "${RED}REFUSING: sandbox $sb is in namespace '$got', not '$want'.${NC}" >&2
        return 1
    fi
}

# prom 'QUERY' : prints "<instance-or-job> <value>" per series.
prom() {
    curl -s --data-urlencode "query=$1" "$PROM_URL/api/v1/query" \
        | python3 -c "import json,sys; [print(f\"{m['metric'].get('instance', m['metric'].get('pod', m['metric'].get('job','?'))):<40} {m['value'][1]}\") for m in json.load(sys.stdin)['data']['result']]" 2>/dev/null \
        || echo "(query failed: is Prometheus reachable at $PROM_URL ?)"
}
