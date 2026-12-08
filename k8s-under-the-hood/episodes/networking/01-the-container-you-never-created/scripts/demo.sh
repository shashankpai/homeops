#!/bin/bash
# =============================================================================
# Networking Arc, Part 01 — The Container You Never Created
#
# Every Pod comes with a hidden container: the pause container, created
# silently before yours. This guided demo finds it, catches it being created,
# takes it apart, shows what it shares, and then breaks things to show what
# the Pod's IP really belongs to.
#
# Steps (the lab exercises P1-P7):
#   P1 count      Pods per kubectl vs sandboxes per crictl
#   P2 locate     the sandbox and its pause container
#   P3 catch      containerd events: pause is created first
#   P4 anatomy    process tree, tiny image, no shell
#   P5 share      namespace inodes; localhost; shareProcessNamespace
#   P6 break      kill the app container (IP same) vs stop the sandbox (new IP)
#   P7 cost       pause scope in the Pod cgroup; metrics
#
# Destructive steps (P6) only ever touch the pause-lab namespace; the script
# refuses to stop any sandbox outside it.
#
# NOTE: command output formats (crictl, k3s ctr) are confirmed on the lab
# before recording; see _shared/README.md "verify-on-lab".
# =============================================================================
set -euo pipefail

EP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "$EP_DIR/../_shared/lib.sh"

NS="pause-lab"
MAN="$EP_DIR/manifests"

apply_pod() { sed "s/__WORKER_NODE__/$NODE/" "$MAN/$1" | kubectl apply -f -; }

# newest READY sandbox id for a Pod name in the lab namespace
sandbox_of() {
    node_bash "$NODE_IP" 'sudo crictl pods --namespace "$1" --name "$2" --state ready -q | head -1' "$NS" "$1"
}

pod_ip() { kubectl get pod "$1" -n "$NS" -o jsonpath='{.status.podIP}'; }
pod_restarts() { kubectl get pod "$1" -n "$NS" -o jsonpath='{.status.containerStatuses[0].restartCount}'; }

banner "NETWORKING ARC, PART 01: The Container You Never Created"

# --- Preflight ---------------------------------------------------------------
banner "Preflight: pick the worker, create the lab namespace"

NODE="$(pick_worker)"
NODE_IP="$(node_ip "$NODE")"
echo -e "${GREEN}Worker:${NC} $NODE ($NODE_IP)"

if ! node_bash "$NODE_IP" 'sudo crictl version >/dev/null && command -v jq >/dev/null && echo ok' | grep -q ok; then
    echo -e "${RED}Cannot run crictl/jq on $NODE_IP over SSH (key: $LAB_SSH_KEY).${NC}"
    exit 1
fi
kubectl apply -f "$MAN/namespace.yaml"

# --- P1 count -----------------------------------------------------------------
banner "P1 — COUNT: how many Pods vs how many sandboxes on this node?"

echo -e "${YELLOW}kubectl's count of Pods on $NODE:${NC}"
KUBECTL_COUNT=$(kubectl get pods -A --field-selector "spec.nodeName=$NODE" --no-headers | wc -l | tr -d ' ')
echo "  $KUBECTL_COUNT"
echo -e "${YELLOW}crictl's count of sandboxes on the node:${NC}"
SANDBOX_COUNT=$(node_bash "$NODE_IP" 'sudo crictl pods -q | wc -l' | tr -d ' ')
echo "  $SANDBOX_COUNT"
echo ""
echo -e "${YELLOW}Every Pod, including every kube-system Pod and every host-network Pod,"
echo -e "${YELLOW}has a sandbox, and a pause container inside it. (Counts differ slightly"
echo -e "${YELLOW}if terminated Pods or not-yet-garbage-collected sandboxes exist: that's"
echo -e "${YELLOW}the point to point at, not an error.)${NC}"

wait_enter "P1 done"

# --- P2 locate ----------------------------------------------------------------
banner "P2 — LOCATE: the sandbox and its pause container"

apply_pod hidden-pod.yaml
kubectl wait --for=condition=Ready pod/hidden -n "$NS" --timeout=120s
echo ""
echo -e "${YELLOW}kubectl: ONE container, 1/1:${NC}"
kubectl get pod hidden -n "$NS"

SB=$(sandbox_of hidden)
echo ""
echo -e "${YELLOW}crictl pods: the SANDBOX (this is the pause world):${NC}"
node_bash "$NODE_IP" 'sudo crictl pods --namespace "$1" --name "$2"' "$NS" hidden
echo ""
echo -e "${YELLOW}crictl ps: only the APP container is listed; pause is not:${NC}"
node_bash "$NODE_IP" 'sudo crictl ps --pod "$1"' "$SB"
echo ""
echo -e "${YELLOW}containerd's own view (namespace k8s.io): the sandbox id is a real container running the pause image:${NC}"
node_bash "$NODE_IP" 'sudo k3s ctr -n k8s.io containers ls | grep -E "^CONTAINER|$(echo "$1" | cut -c1-12)" || echo "(not listed: see lab-guide verify note)"' "$SB"

wait_enter "P2 done"

# --- P3 catch -------------------------------------------------------------------
banner "P3 — CATCH: watch the pause container being created"

NODE="$NODE" bash "$EP_DIR/scripts/catch-pause.sh"

wait_enter "P3 done"

# --- P4 anatomy -----------------------------------------------------------------
banner "P4 — ANATOMY: what is this thing?"

SB2=$(sandbox_of two-containers)
node_bash "$NODE_IP" '
SB="$1"
PAUSE_PID=$(sudo crictl inspectp "$SB" | jq -r .info.pid)
SHIM=$(ps -o ppid= -p "$PAUSE_PID" | tr -d " ")
echo "--- the pause process (sandbox $SB)"
ps -o pid,ppid,stat,rss,args -p "$PAUSE_PID"
echo ""
echo "--- everything under this Pod'"'"'s shim (pid $SHIM): pause + both app containers"
ps -o pid,ppid,stat,rss,args --ppid "$SHIM"
echo ""
echo "--- what is inside the pause image root (no shell, no tools):"
sudo ls /proc/$PAUSE_PID/root/ | head -20
echo ""
echo "--- the pause image on disk:"
sudo crictl images | grep -i -E "^IMAGE|pause" || true
' "$SB2"
echo ""
echo -e "${YELLOW}STAT S = sleeping. RSS is tiny. It does nothing but hold the namespaces"
echo -e "${YELLOW}open (and reap zombies if it is PID 1). That is the whole job.${NC}"

wait_enter "P4 done"

# --- P5 share --------------------------------------------------------------------
banner "P5 — SHARE: what do the containers in a Pod have in common?"

node_bash "$NODE_IP" '
SB="$1"
PAUSE_PID=$(sudo crictl inspectp "$SB" | jq -r .info.pid)
for c in $(sudo crictl ps --pod "$SB" -q); do
  PID=$(sudo crictl inspect "$c" | jq -r .info.pid)
  NAME=$(sudo crictl inspect "$c" | jq -r .status.metadata.name)
  echo "== container $NAME (pid $PID) vs pause (pid $PAUSE_PID)"
  for ns in net ipc uts pid mnt; do
    printf "  %-4s pause=%-22s app=%s\n" "$ns" "$(sudo readlink /proc/$PAUSE_PID/ns/$ns)" "$(sudo readlink /proc/$PID/ns/$ns)"
  done
done
' "$SB2"
echo ""
echo -e "${YELLOW}net, ipc, uts: SAME inode (shared via pause). pid, mnt: different.${NC}"
echo ""
echo -e "${YELLOW}Proof of shared localhost: the sidecar fetches the server's 127.0.0.1:8080:${NC}"
kubectl logs two-containers -n "$NS" -c sidecar --tail=3

echo ""
echo -e "${YELLOW}And the PID namespace? Default Pod: pause is invisible from inside:${NC}"
kubectl exec hidden -n "$NS" -- ps
echo ""
echo -e "${YELLOW}With shareProcessNamespace: true, /pause shows up as PID 1:${NC}"
apply_pod shared-pid.yaml
kubectl wait --for=condition=Ready pod/shared-pid -n "$NS" --timeout=120s
kubectl exec shared-pid -n "$NS" -- ps

wait_enter "P5 done"

# --- P6 break ---------------------------------------------------------------------
banner "P6 — BREAK IT: what does the Pod's IP belong to?"

# same standalone script the manual path and the narration use, so every path
# prints the identical line
snapshot() { NODE="$NODE" bash "$EP_DIR/scripts/snapshot.sh" "$1" hidden; }

echo -e "${YELLOW}Baseline:${NC}"
snapshot BEFORE

echo ""
echo -e "${YELLOW}Experiment A: kill the APP container (kubelet restarts it):${NC}"
SB=$(sandbox_of hidden)
node_bash "$NODE_IP" 'sudo crictl stop "$(sudo crictl ps --pod "$1" -q | head -1)" >/dev/null && echo "app container stopped"' "$SB"
for _ in $(seq 1 30); do
    [ "$(pod_restarts hidden)" != "0" ] && break
    sleep 2
done
kubectl wait --for=condition=Ready pod/hidden -n "$NS" --timeout=60s >/dev/null
snapshot AFTER-A
echo -e "${GREEN}-> restarts +1, but the IP and the network namespace are UNCHANGED: pause kept them alive.${NC}"

echo ""
echo -e "${YELLOW}Experiment B: stop the SANDBOX (the pause container goes with it):${NC}"
SB=$(sandbox_of hidden)
guard_namespace "$NODE_IP" "$SB" "$NS"
node_bash "$NODE_IP" 'sudo crictl stopp "$1" >/dev/null && echo "sandbox stopped"' "$SB"

OLD_IP=$(pod_ip hidden)
for _ in $(seq 1 45); do
    NEW_SB=$(sandbox_of hidden || true)
    if [ -n "$NEW_SB" ] && [ "$NEW_SB" != "$SB" ] && [ "$(pod_ip hidden)" != "$OLD_IP" ]; then break; fi
    sleep 2
done
kubectl wait --for=condition=Ready pod/hidden -n "$NS" --timeout=60s >/dev/null || true
snapshot AFTER-B
echo -e "${GREEN}-> new sandbox, new namespace, usually a new IP, attempt +1: SAME Pod name, different IP.${NC}"
echo -e "${GREEN}   The Pod IP belongs to the sandbox, not to your app.${NC}"

wait_enter "P6 done"

# --- P7 cost ----------------------------------------------------------------------
banner "P7 — COST: where does pause live in the Pod's cgroup?"

POD_UID=$(kubectl get pod hidden -n "$NS" -o jsonpath='{.metadata.uid}')
QOS=$(kubectl get pod hidden -n "$NS" -o jsonpath='{.status.qosClass}' | tr '[:upper:]' '[:lower:]')
node_bash "$NODE_IP" '
UID_US="$(echo "$1" | tr - _)"
QOS="$2"
if [ "$QOS" = "guaranteed" ]; then
  CG="/sys/fs/cgroup/kubepods.slice/kubepods-pod${UID_US}.slice"
else
  CG="/sys/fs/cgroup/kubepods.slice/kubepods-${QOS}.slice/kubepods-${QOS}-pod${UID_US}.slice"
fi
echo "Pod cgroup: $CG"
echo "--- container scopes inside it (one is pause, one is your app):"
sudo ls -d "$CG"/cri-containerd-*.scope 2>/dev/null || sudo ls "$CG"
echo "--- pod-level memory.current (includes pause):"
sudo cat "$CG/memory.current"
' "$POD_UID" "$QOS"

echo ""
echo -e "${YELLOW}In Prometheus (see promql/queries.md):${NC}"
echo "  kubelet_running_pods vs running containers per node"
echo "  pod-level working set minus app-container working set = the shared overhead"
echo ""
echo -e "${YELLOW}And the failure mode: if the node can't pull the sandbox (pause) image,"
echo -e "${YELLOW}every new Pod sticks in ContainerCreating with FailedCreatePodSandBox."
echo -e "${YELLOW}Where the node looks for it:${NC}"
node_bash "$NODE_IP" 'sudo grep -i sandbox /var/lib/rancher/k3s/agent/etc/containerd/config.toml || echo "(setting not found in this version: see lab-guide verify note)"'

echo ""
echo -e "${CYAN}Next: Part 02. That namespace holds only a down loopback. Who gives it an IP? The CNI.${NC}"
echo -e "${GREEN}Demo complete. Cleanup: make cleanup-net01${NC}"
