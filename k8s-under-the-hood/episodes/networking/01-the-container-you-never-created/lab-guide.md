# The Container You Never Created
## Lab Guide & Runbook

> **Networking Arc, Part 01.**
> You ran one container. How many are running on the node? Every Pod comes
> with a hidden extra container, the **pause container**, created silently
> before yours and invisible to `kubectl`. This lab finds it, catches it being
> created, takes it apart, and breaks things to show what the Pod's IP really
> belongs to.

**Quick demo:** `make demo-net01` (guided, interactive) · **Cleanup:** `make cleanup-net01`

**Two ways to run this demo:**

- **Guided**: `make demo-net01` walks exercises P1-P7 with pauses between them.
- **Manual, exercise by exercise**: follow Sections 4-10 below and run each
  command by hand. Better for recording: you control the timing, and any
  exercise can be re-taken alone. Every command the script runs is in this
  guide. `scripts/catch-pause.sh` re-runs just P3.

> **Command output below was captured on the lab** (2026-12-08, K3s, worker
> `192.168.1.82`). Items still marked *(confirm)* are on the verify-on-lab list at the end.

---

## Table of Contents

- [Recording Run-Sheet (start here)](#recording-run-sheet-start-here)
- [1. Episode Overview](#1-episode-overview)
- [2. Learning Objectives](#2-learning-objectives)
- [3. Lab Architecture](#3-lab-architecture)
- [4. Prerequisites and Setup](#4-prerequisites-and-setup)
- [5. P1: Count](#5-p1-count)
- [6. P2: Locate](#6-p2-locate)
- [7. P3: Catch It Being Born](#7-p3-catch-it-being-born)
- [8. P4: Anatomy](#8-p4-anatomy)
- [9. P5: What Pods Share](#9-p5-what-pods-share)
- [10. P6: Break It](#10-p6-break-it)
- [11. P7: The Hidden Cost](#11-p7-the-hidden-cost)
- [12. Metrics: The Episode Dashboard](#12-metrics-the-episode-dashboard)
- [13. Cleanup](#13-cleanup)
- [Troubleshooting the Sandbox](#troubleshooting-the-sandbox)
- [Troubleshooting](#troubleshooting)
- [Verify on the Lab](#verify-on-the-lab)

---

## Recording Run-Sheet (start here)

**The rule:** every command block in `narration.md` is copied verbatim from
the lab-guide section named below. To record, read the narration phase and
run that section's commands, in this order.

**Two terminals, open for the whole recording** (variables persist in each):

- **Terminal A: workstation** (`kubectl`, `apply_pod`, `snapshot.sh`)
- **Terminal B: SSH session on the worker** (`crictl`, `k3s ctr`, `/proc`)

**Pre-roll (off camera, once):** run Section 4 (setup), which also defines the
`apply_pod` helper. Start from a clean slate with `make cleanup-net01` if a
previous take left `pause-lab` behind. Do **not** deploy `hidden` yet: Phase 1
deploys it on camera.

| Narration phase | Run this section | Terminal | Notes |
|---|---|---|---|
| 1 Hook | Section 6 P2, **first block** (`apply_pod hidden-pod.yaml`, `kubectl get pod`), then the first `crictl pods` line | A, then B | the deploy happens on camera |
| 2 Where is it? | Section 5 P1 (counts), then the rest of Section 6 P2 (`SB`, `crictl ps`, `ctr`) | A, then B | P1 comes after the hook's deploy, so `hidden` already exists |
| 3 Catch it being born | Section 7 P3, **two panes** | B (pane 1) + A (pane 2) | to re-take, `catch-pause.sh` re-runs it |
| 4 Anatomy | Section 8 P4 | B | defines `SB2` for `two-containers` |
| 5 Shared namespaces | Section 9 P5 | B, then A | reuses `SB2`; `apply_pod shared-pid.yaml` |
| 6 Break it | Section 10 P6 | B for `crictl`, A for `snapshot.sh` | define `SB` for `hidden` first |
| 7 Hidden cost | Section 11 P7 | A, then B | |
| 8 Outro | nothing to run | | |

**Variable names are fixed across the guide and the narration:** `SB` is the
sandbox of `hidden`; `SB2` is the sandbox of `two-containers`.

---

## 1. Episode Overview

`kubectl get pod` says `1/1`. The node says otherwise. By the end you can find
the pause container, watch it being created, explain what it holds open, and
predict what happens to the Pod's IP when each piece dies.

Covers steps **4-5** of the arc's 10-step map: the sandbox's network namespace
is created, and the pause container starts and holds it open.

## 2. Learning Objectives

- Explain what a Pod **sandbox** is and why `kubectl` never shows it
- Find a Pod's sandbox and pause container with `crictl` and containerd
- Watch the pause container being created, before the app container
- Show which namespaces containers in a Pod share (net, ipc, uts) and which
  they don't (pid, mnt)
- Explain why killing an app container keeps the Pod's IP but stopping the
  sandbox changes it
- Know the failure mode when the sandbox image can't be pulled

## 3. Lab Architecture

```
  worker node
  ┌────────────────────────────────────────────────────────────┐
  │  containerd shim (one per Pod)                              │
  │   ├── pause    <- the container you never created           │
  │   │             lives in the sandbox's net/ipc/uts namespaces│
  │   └── app      <- your container, joins those namespaces     │
  │                                                              │
  │  Pod IP == the sandbox's network namespace                   │
  └────────────────────────────────────────────────────────────┘
```

Three lab Pods in the `pause-lab` namespace, all pinned to one worker:

| Pod | Purpose |
|---|---|
| `hidden` | one container; located (P2) and broken (P6) |
| `two-containers` | server + sidecar sharing `localhost`; the creation capture (P3), anatomy (P4), namespace comparison (P5) |
| `shared-pid` | `shareProcessNamespace: true`; makes `/pause` visible as PID 1 (P5) |

## 4. Prerequisites and Setup

- The lab is up (`make verify` passes) and Prometheus/Grafana are running
- SSH access to the worker with `lab/ssh/id_rsa` (node names are IPs in this lab)
- `jq` on the worker (installed by the lab's Ansible playbook)
- The dashboard imported in Grafana: `dashboards/pause-container.json`
  (uid `net01-pause`; Grafana at http://192.168.1.81:30300, admin/admin)

```bash
export KUBECONFIG=~/.kube/config-k8suth

# pick a worker; node names are IPs in this lab
NODE=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{.items[0].metadata.name}')
NODE_IP=$(kubectl get node $NODE -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' | tr ' ' '\n' | grep -m1 -E '^[0-9]+(\.[0-9]+){3}$')

kubectl apply -f episodes/networking/01-the-container-you-never-created/manifests/namespace.yaml

# helper: apply a lab manifest pinned to this worker (fills in the node name).
# Run from the repo root.
apply_pod() { sed "s/__WORKER_NODE__/$NODE/" "episodes/networking/01-the-container-you-never-created/manifests/$1" | kubectl apply -f -; }

ssh -i lab/ssh/id_rsa ubuntu@$NODE_IP      # Terminal B: the node commands below run here
```

Commands marked **[node]** run on the worker; the rest run on your workstation.

## 5. P1: Count

```bash
# workstation: Pods kubectl thinks are on this node
kubectl get pods -A --field-selector spec.nodeName=$NODE --no-headers | wc -l

# [node] sandboxes the container runtime knows about
sudo crictl pods -q | wc -l
```

Every Pod has a sandbox, including kube-system Pods and host-network Pods.
The counts differ slightly if terminated Pods or not-yet-collected sandboxes
exist; that's the point to point at, not an error.

Observed on the lab: `14` Pods per kubectl, `16` sandboxes per crictl.

## 6. P2: Locate

```bash
# workstation: deploy the one-container Pod
apply_pod hidden-pod.yaml
kubectl wait --for=condition=Ready pod/hidden -n pause-lab --timeout=120s
kubectl get pod hidden -n pause-lab          # READY 1/1: one container
```

```bash
# [node] the SANDBOX (the pause world)
sudo crictl pods --namespace pause-lab --name hidden
SB=$(sudo crictl pods --namespace pause-lab --name hidden --state ready -q | head -1)

# [node] only the APP container is listed: pause is not a CRI "container"
sudo crictl ps --pod $SB

# [node] containerd's own view: the sandbox id is a real container running the pause image (confirm)
sudo k3s ctr -n k8s.io containers ls | grep -E "^CONTAINER|${SB:0:12}"
```

`crictl pods` lists sandboxes; `crictl ps` lists app containers. The pause
container exists only in containerd's own listing, with the pause image.

Observed on the lab:

```text
POD ID              CREATED             STATE               NAME                NAMESPACE           ATTEMPT
f91249a071353       6 seconds ago       Ready               hidden              pause-lab           0
```

`k3s ctr -n k8s.io containers ls` lists the same sandbox id with image `docker.io/rancher/mirrored-pause:3.10.2`.

## 7. P3: Catch It Being Born

Silent creation made loud. Stream containerd's events on the node while a new
Pod is created. **This is what the narration shows**, live, in two panes:

```bash
# [node] pane 1 (Terminal B): stream creation events live; Ctrl-C when done
sudo k3s ctr events | grep --line-buffered "/containers/create" | cut -c1-260
```

```bash
# workstation, pane 2 (Terminal A): create the Pod
kubectl delete pod two-containers -n pause-lab --ignore-not-found
apply_pod two-containers.yaml
kubectl wait --for=condition=Ready pod/two-containers -n pause-lab --timeout=120s
```

**Unattended / re-take version:** `catch-pause.sh` does the same thing in one
command (it records the events to a file for 40 s, creates the Pod, then
prints the create events in order). It is what the guided demo calls:

```bash
bash episodes/networking/01-the-container-you-never-created/scripts/catch-pause.sh
```

Observed: three create events in order. **The first has the pause image**
(`docker.io/rancher/mirrored-pause:3.10.2`); the next two have `busybox:1.36`.
`kubectl`'s view of the same Pod
lists only the two busybox containers, and no Kubernetes event mentions the
sandbox on success. (On failure, `FailedCreatePodSandBox` names it.)

## 8. P4: Anatomy

```bash
# [node] SB2 = the sandbox of two-containers (SB stays the sandbox of hidden)
SB2=$(sudo crictl pods --namespace pause-lab --name two-containers --state ready -q | head -1)
PAUSE_PID=$(sudo crictl inspectp $SB2 | jq -r .info.pid)
SHIM=$(ps -o ppid= -p $PAUSE_PID | tr -d ' ')

ps -o pid,ppid,stat,rss,args -p $PAUSE_PID          # the pause process
ps -o pid,ppid,stat,rss,args --ppid $SHIM            # everything under this Pod's shim
sudo ls /proc/$PAUSE_PID/root/                        # what's inside the pause image
sudo crictl images | grep -i -E "^IMAGE|pause"        # its size
```

What to point at:

- **One shim per Pod**, with `pause` and both app containers as its children
- **STAT `S`** (sleeping) and a tiny RSS: it does nothing
- **No shell, no tools** in the image root: you can't `exec` into it, and
  there's nothing to run if you could
- Its two jobs: hold the namespaces open, and reap zombie processes when it is
  the Pod's PID 1 (see P5)

## 9. P5: What Pods Share

First, what the runtime told the pause container to do. The network namespace
entry should carry a **path** (the runtime created it for the sandbox); the
IPC/UTS entries should not (the pause container creates them) *(confirm)*:

```bash
# [node]
sudo crictl inspectp $SB2 | jq '.info.runtimeSpec.linux.namespaces'
```

Then compare each container's namespaces with pause's:

```bash
# [node] compare each container's namespaces with pause's (SB2 from P4)
PAUSE_PID=$(sudo crictl inspectp $SB2 | jq -r .info.pid)
for c in $(sudo crictl ps --pod $SB2 -q); do
  PID=$(sudo crictl inspect $c | jq -r .info.pid)
  NAME=$(sudo crictl inspect $c | jq -r .status.metadata.name)
  echo "== $NAME (pid $PID) vs pause (pid $PAUSE_PID)"
  for ns in net ipc uts pid mnt; do
    printf "  %-4s pause=%-22s app=%s\n" $ns "$(sudo readlink /proc/$PAUSE_PID/ns/$ns)" "$(sudo readlink /proc/$PID/ns/$ns)"
  done
done
```

**net, ipc, uts: same inode** (shared through pause). **pid, mnt: different.**

Observed on the lab (sidecar vs pause): net `4026532803`, ipc `4026532864`,
uts `4026532863` identical; pid `4026532865` vs `4026532870`, mnt `4026532862`
vs `4026532869` different.

Shared `localhost`, proven by the sidecar reaching the server's loopback:

```bash
kubectl logs two-containers -n pause-lab -c sidecar --tail=3
# hello from the server container
```

And the PID namespace, the one thing not shared by default:

```bash
kubectl exec hidden -n pause-lab -- ps          # pause invisible: PID 1 is your own sleep

apply_pod shared-pid.yaml
kubectl wait --for=condition=Ready pod/shared-pid -n pause-lab --timeout=120s
kubectl exec shared-pid -n pause-lab -- ps      # /pause is PID 1
```

## 10. P6: Break It

**Safety:** this exercise stops containers and sandboxes. Run it only against
the `pause-lab` Pods. The guided script refuses to stop any sandbox outside
that namespace; by hand, check first:

```bash
# [node] SB = the sandbox of hidden (re-run this after the sandbox is rebuilt)
SB=$(sudo crictl pods --namespace pause-lab --name hidden --state ready -q | head -1)

# [node] safety check, must print: pause-lab
sudo crictl inspectp $SB | jq -r .status.metadata.namespace
```

**Snapshot** (Terminal A): run before the experiments and after each one. It
prints the sandbox id, Pod IP, restarts, network-namespace inode and sandbox
attempt on one line, the same line the guided demo prints:

```bash
bash episodes/networking/01-the-container-you-never-created/scripts/snapshot.sh BEFORE
bash episodes/networking/01-the-container-you-never-created/scripts/snapshot.sh AFTER-A
bash episodes/networking/01-the-container-you-never-created/scripts/snapshot.sh AFTER-B
```

Observed on the lab:

```text
BEFORE    sandbox=f91249a07135  ip=10.42.2.90      restarts=0  netns=net:[4026532737] attempt=0
AFTER-A   sandbox=f91249a07135  ip=10.42.2.90      restarts=1  netns=net:[4026532737] attempt=0
AFTER-B   sandbox=7ba79219b531  ip=10.42.2.93      restarts=2  netns=net:[4026532737] attempt=1
```

Manual run (exercise by exercise, same day):

```text
BEFORE    sandbox=1280ab01541b ip=10.42.2.94    restarts=0  netns=net:[4026532737] attempt=0
AFTER-A   sandbox=1280ab01541b ip=10.42.2.94    restarts=1  netns=net:[4026532737] attempt=0
AFTER-B   sandbox=954a5aebcff1 ip=10.42.2.98    restarts=2  netns=net:[4026532737] attempt=1
```

(What it gathers, if you want to run the pieces by hand: `readlink
/proc/<pause pid>/ns/net` for the netns inode, `crictl inspectp $SB | jq -r
.status.metadata.attempt` for the attempt, and `kubectl get pod hidden -n
pause-lab -o jsonpath=...` for the IP and restarts.)

**Experiment A: kill the app container.**

```bash
# [node]
sudo crictl stop $(sudo crictl ps --pod $SB -q | head -1)
```

The kubelet restarts it: `restarts` goes up by 1, but the **IP and the netns
inode are unchanged**. The sandbox (and its pause container) kept the
namespace alive.

**Experiment B: stop the sandbox.**

```bash
# [node] after confirming the namespace above is pause-lab
sudo crictl stopp $SB
```

The kubelet builds a **new sandbox**: a new pause container, a new sandbox id,
and (usually) a **new IP**. The sandbox `attempt` goes up. Same Pod name, same
app image, different IP. On the lab the netns inode was unchanged across the
rebuild (`net:[4026532737]`), so compare the sandbox id and `attempt`, not the
inode, to see the rebuild. What `restarts` shows for the app
containers after a sandbox change should be confirmed on this version *(confirm)*.

> **The lesson:** the Pod IP belongs to the sandbox, not to your app.

## 11. P7: The Hidden Cost

```bash
# workstation
POD_UID=$(kubectl get pod hidden -n pause-lab -o jsonpath='{.metadata.uid}')
QOS=$(kubectl get pod hidden -n pause-lab -o jsonpath='{.status.qosClass}' | tr '[:upper:]' '[:lower:]')
echo $POD_UID $QOS
```

```bash
# [node] Burstable shown; Guaranteed Pods skip the QoS directory.
# This is the same pod-UID derivation as Season 1 Episode 1.
UID_US=${POD_UID//-/_}
CG=/sys/fs/cgroup/kubepods.slice/kubepods-burstable.slice/kubepods-burstable-pod${UID_US}.slice
sudo ls -d $CG/cri-containerd-*.scope      # one scope is pause, one is your app
sudo cat $CG/memory.current                # pod-level memory, includes pause
```

Observed on the lab: two `cri-containerd-*.scope` entries (pause and app) and
`memory.current` = `684032` bytes (guided run) and `618496` bytes (manual run).

Pause's footprint is small, but it is paid once per Pod. Across a node with
100 Pods that's 100 extra processes and a measurable slice of memory, and it
shows up in pod-level metrics (next section).

**The failure mode:** if the node can't pull the sandbox image, every new Pod
sticks in `ContainerCreating` with `FailedCreatePodSandBox` (classic in
air-gapped clusters). Where the node is told which image to use:

```bash
# [node] (confirm the setting name on this K3s version)
sudo grep -i sandbox /var/lib/rancher/k3s/agent/etc/containerd/config.toml
sudo crictl images | grep -i pause
```

## 12. Metrics: The Episode Dashboard

Dashboard "Networking Part 01: The Container You Never Created" (uid
`net01-pause`). **Metric and label names are confirmed on the lab before
recording.**

| Panel | Query | What it shows |
|---|---|---|
| Sandboxes vs containers | `kubelet_running_pods` and `kubelet_running_containers{container_state="running"}` | one counts Pods (sandboxes), the other app containers |
| Pause overhead | pod-level working set (empty `container` label) minus app-container working set, `namespace="pause-lab"` | the shared overhead per Pod |
| Pod IP over time | `kube_pod_info{namespace="pause-lab"}` legend `{{pod}} {{pod_ip}}` | the IP changing when the sandbox is rebuilt (P6 Experiment B) |
| App restarts | `kube_pod_container_status_restarts_total{namespace="pause-lab"}` | Experiment A's restart |

Callback: the lab's `MemoryNearLimit` alert already excludes `container="POD"`
(an older label for the sandbox's series). Confirm what K3s emits.

The full query set is in `promql/queries.md`.

## 13. Cleanup

```bash
make cleanup-net01
# or: kubectl delete namespace pause-lab
```

No cluster configuration was changed by this episode.

---

## Troubleshooting the Sandbox

When a Pod is stuck, the first question is whether the problem is in the
sandbox or in your app. **If `kubectl logs` shows output, the sandbox started.**
If there are no logs, look at the sandbox level first.

**Incidents that come from the sandbox or pause container**

| Incident | What you see | Root cause | On this lab |
|---|---|---|---|
| Sandbox image can't be pulled | every new Pod on one node stuck in `ContainerCreating`, `FailedCreatePodSandBox` | the node can't fetch the pause image | narrated only: would block every new Pod on the node |
| CNI fails during sandbox setup | `FailedCreatePodSandBox` naming the network plugin; no Pod IP | CNI config or binary missing or broken | narrated only; see Part 02 |
| Pod IP changes after a sandbox rebuild | clients with a hardcoded IP fail while the Pod shows `1/1 Running` | the client assumed a fixed IP; the sandbox owns it | reproduced (Section 10) |
| Node PID exhaustion | `fork: Resource temporarily unavailable`; new Pods fail | each Pod adds a shim and a pause process on top of the app processes | not verified here |
| Zombie processes pile up | processes in `Z` state | without `shareProcessNamespace`, pause isn't PID 1 and can't reap orphans | safe in a test Pod |
| Sandbox leaks | `crictl pods` shows more sandboxes than `kubectl` shows Pods | stale or NotReady sandboxes left after failures | seen on this lab (Section 5) |

**Triage steps, in order**

1. **Read the Pod's state and events.** `kubectl describe pod hidden -n pause-lab`.
   `ContainerCreating` with `FailedCreatePodSandBox` points at the sandbox.
   `CrashLoopBackOff` points at the app.
2. **Check the sandboxes and their states.** [node]
   `sudo crictl pods --namespace pause-lab --name hidden --state all`.
   Look for `NotReady` entries and the `attempt` count.
3. **Compare the sandbox's IP with the Pod's IP.** [node] `sudo crictl inspectp $SB`
   against `kubectl get pod hidden -n pause-lab -o wide`. A mismatch means the
   sandbox was rebuilt.
4. **Check the runtime logs.** [node] `sudo journalctl -u k3s --no-pager | grep -i sandbox | tail -20`.
   This usually names the failing step.
5. **Check the pause image is present.** [node] `sudo crictl images | grep -i pause`.
   If it's missing and the node has no registry access, that's the image-pull case.
6. **Check the CNI config and binaries.** [node] `ls /var/lib/rancher/k3s/agent/etc/cni/net.d`
   and the plugin directory under `/var/lib/rancher/k3s/data/`. Confirm the node
   reports `Ready`: `kubectl get nodes`.
7. **Check the Pod's process limit.** [node] read `pids.current` and `pids.max` in the
   Pod's cgroup, using the path from Section 11.
8. **Check the client last.** If it calls the Pod IP directly, switch it to a
   Service name. The IP is not a stable identifier.

Steps 2 to 4 are safe on the lab. Steps 5 to 7 are the ones to explain on camera
without reproducing the failure on a shared node.

---

## Troubleshooting

**`sudo k3s ctr ...` fails or shows no containers** — on K3s the containerd
CLI is reached through the `k3s` binary, and sandboxes live in the `k8s.io`
namespace. If sandboxes don't appear as containers on this version (newer
containerd sandbox API), fall back to `crictl pods` / `crictl inspectp` for
everything except the pause *image* name *(confirm)*.

**`crictl` says it can't connect** — run it with `sudo` on the node (K3s's
`crictl` is a wrapper that picks the right endpoint).

**No creation events captured in P3** — the stream only sees events after it
starts. Make sure the stream is running *before* applying the Pod, and that the
Pod was deleted first (`catch-pause.sh` does both).

**The sidecar logs are empty** — it sleeps 3 s before its first request; wait a
few seconds and re-run `kubectl logs`.

**`ps` inside `shared-pid` doesn't show `/pause`** — confirm
`shareProcessNamespace: true` is in the applied Pod, and that you're running
the busybox `ps` (it prints the process table of the shared PID namespace).

**After stopping the sandbox the IP did NOT change** — host-local IPAM hands
out the next free address, so the same IP is possible if nothing else was
allocated in between. Compare the sandbox id and the sandbox `attempt`
instead: those change on a rebuild. On the lab the netns inode was also unchanged
after the rebuild, so it is not a reliable signal here.

**The new sandbox never appears** — wait up to ~60 s; the kubelet reacts on its
next sync. If it never does, `kubectl describe pod hidden -n pause-lab` shows
the reason; delete and recreate the Pod.

**Node SSH fails** — the key is `lab/ssh/id_rsa` from the repo root; node names
are IPs in this lab.

## Verify on the Lab

Assumptions not yet confirmed on your nodes:

1. How to invoke containerd's CLI on K3s (`k3s ctr`) and that sandboxes appear
   as containers in its `k8s.io` namespace.
2. The pause image name/tag K3s uses, and the sandbox-image setting in its
   generated containerd config.
3. The process-tree shape (one shim per Pod; pause and app as children).
4. Whether `crictl` has an events stream here (this guide uses containerd's).
5. What `RESTARTS` and container status show after the **sandbox** is stopped.
   Lab result: restarts went to 2 and the sandbox `attempt` to 1. The netns inode
   did not change. Confirm on other nodes before relying on that.
6. The cAdvisor label for sandbox series (`container=""` vs `container="POD"`)
   and the exact `kubelet_running_*` metric names.
7. That `ps` in `shared-pid` shows `/pause` as PID 1.
8. The Pod cgroup directory contents on K3s.
9. **Who creates which namespace.** With containerd the runtime creates the
   sandbox's network namespace itself (a path under `/var/run/netns`) and the
   pause container runs inside it; IPC/UTS are created by the pause container.
   Check the `crictl inspectp ... runtimeSpec.linux.namespaces` output in P5
   and fix the sub-labels in visual V6 if it differs.
10. **Order of pause *start* vs CNI ADD** (steps 5 and 6 of the arc map). The
    create event for pause comes first, but the pause process may start only
    after the CNI has run. Compare the `/tasks/start` event time with the CNI
    activity in containerd's log before putting any timing on screen.
