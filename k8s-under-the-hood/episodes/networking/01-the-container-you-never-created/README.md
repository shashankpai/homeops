# The Container You Never Created

> **Networking Arc, Part 01 (prequel).** ~16 min.
> You ran one container. How many are running on the node? Every Pod comes
> with a hidden extra container, the **pause container**, created silently
> before yours and invisible to `kubectl`. We catch it being born, take it
> apart, and show what happens when it dies.

**Status:** Built, awaiting a lab run (all artifacts written and statically
checked; command output formats still to be confirmed on the lab).
**Quick demo:** `make demo-net01` · **Cleanup:** `make cleanup-net01`
**The manual (exercise by exercise, for recording):** [lab-guide.md](lab-guide.md)
**Series:** Part 01 of 4. Parts 02-04 build on this one; see
[the arc overview](../README.md) and the shared notes in [_shared](../_shared/README.md).
**Working title / SEO:** "What Is the Pause Container in Kubernetes?"

---

## The Mystery

`kubectl get pod` says `1/1`. The node says otherwise. By the end viewers can
find the pause container, watch it being created, explain what it holds open,
and predict what happens to the Pod's IP when each piece dies.

Covers steps **4-5** of the arc's 10-step map (network namespace creation,
pause container start).

## The Descent (8 phases)

| # | Phase | Time | What we show |
|---|-------|------|--------------|
| 1 | **Hook: one container, two processes** | 0:00-1:00 | `kubectl get pod` says `1/1`; the node says otherwise. Count Pods vs sandboxes. |
| 2 | **Where is it?** | 1:00-3:30 | `crictl pods` (sandboxes) vs `crictl ps` (app containers); containerd's own view listing the pause image. Every Pod has one: kube-system Pods and host-network Pods too. |
| 3 | **Catch it being born** | 3:30-6:30 | Stream containerd events while applying a Pod: the first container created is the **pause image**, before the app container. `kubectl` events never mention it; containerd's logs do. |
| 4 | **Anatomy** | 6:30-9:00 | Process tree on the node: one shim per Pod, with pause and the app as children. A tiny image, a sleeping process, near-zero CPU, no shell to exec into. What it actually does. |
| 5 | **Shared namespaces** | 9:00-11:30 | net/ipc/uts inode numbers match between pause and the app; pid differs. A two-container Pod proves shared `localhost`. `shareProcessNamespace: true` makes `/pause` visible as PID 1. |
| 6 | **Break it** | 11:30-14:00 | Kill the app container: it restarts, **IP and netns unchanged** (pause kept them alive). Stop the sandbox: the kubelet builds a new one, **new sandbox and usually a new IP** (the netns inode was unchanged on the lab). The Pod IP belongs to the sandbox, not your app. |
| 7 | **Hidden cost and failure mode** | 14:00-15:30 | The pause scope inside the Pod's cgroup (Season 1 callback). Sandboxes vs containers in metrics. `FailedCreatePodSandBox` when the sandbox image can't be pulled (classic in air-gapped clusters). |
| 8 | **Outro** | 15:30-16:00 | Bridge: "that namespace is empty except `lo`. Who gives it an IP? The CNI: Part 02." |

---

## The Lab (exercises P1-P7, one per phase 1-7)

| Ex | Task | Shows |
|---|---|---|
| P1 | Count Pods per `kubectl` vs sandboxes per `crictl pods` on one node | the numbers don't match: every Pod has a sandbox, plus system Pods |
| P2 | List sandboxes, then the pause containers through containerd's `k8s.io` namespace | pause is a real container with a real image |
| P3 | Run an events stream in one pane, apply the Pod in another | creation order and timestamps: pause first, app after |
| P4 | `ps -ef --forest`, `/proc/<pid>/status`, image size from `crictl images` | tiny, sleeping, shim-parented |
| P5 | Compare `/proc/<pid>/ns/*` inodes for pause vs app; two-container `localhost` test; `shareProcessNamespace` contrast | what is shared and what isn't |
| P6 | Record IP and netns inode, kill the app container, record again; stop the sandbox, record again | IP survives app restarts, dies with the sandbox |
| P7 | List the Pod's cgroup directory; compare pod-level vs container-level memory | the pause's hidden (small) cost |

### Safety rails for the kill experiments

- Everything runs in a dedicated namespace, `pause-lab`, on a single pinned worker.
- The script **refuses to act on any sandbox outside that namespace** (it checks
  the sandbox's namespace label first), so kube-system sandboxes can never be
  stopped by mistake.
- `cleanup.sh` deletes the namespace; no cluster configuration is changed.

---

## Observability

**Metric and label names must be confirmed on the lab.**

| Panel | Query idea | Shows |
|---|---|---|
| Sandboxes vs containers | `kubelet_running_pods` vs the running-containers metric | one counts Pods (sandboxes), the other app containers |
| Pause overhead | pod-level cAdvisor series (empty container label) minus app-container series | the shared overhead |
| Callback | the lab's `MemoryNearLimit` rule already excludes `container="POD"` | the old label for the sandbox; confirm what K3s emits |

---

## Artifacts

```
episodes/networking/01-the-container-you-never-created/
├── README.md               # this design
├── narration.md, storyboard.md, lab-guide.md,
│   demo-flow-mapping.md, metadata.md
├── promql/queries.md
├── dashboards/*.json
├── manifests/              # hidden-pod.yaml, two-containers.yaml, shared-pid.yaml
└── scripts/                # demo.sh, catch-pause.sh, snapshot.sh, cleanup.sh
```

Make targets: `make demo-net01` / `make cleanup-net01`.
**Shorts:** "Every Pod has a hidden container" (P1-P3 in 60 s); "The Pod IP
belongs to the sandbox, not your app" (P6).

## Verify on the Lab Before Building

1. How to invoke containerd's CLI on K3s (likely via the `k3s` binary) and that
   sandboxes appear as containers in its `k8s.io` namespace.
2. The pause image name and tag K3s uses, and the sandbox-image setting in its
   generated containerd config.
3. The process-tree shape (one shim per Pod, pause and app as children).
4. Whether `crictl` has an events stream here, or whether containerd's own
   events stream must be used.
5. What `RESTARTS` and container status show after the **sandbox** is stopped.
6. The cAdvisor label for sandbox series (`container=""` vs `container="POD"`)
   and the exact `kubelet_running_*` metric names.
7. `shareProcessNamespace: true` behavior with the chosen tools image.
8. The Pod cgroup directory contents on K3s (reusing Episode 1's pod-UID path
   derivation).

---

*Designed 2026-12-08.*
