# Networking Arc: Shared Notes

Things the four Pod-networking parts have in common, so each part's design
doesn't repeat them.

## Shared Pieces

| Piece | Details |
|---|---|
| **Helper functions** | node discovery, an SSH wrapper for the lab nodes, and the safety checks (namespace guard for sandbox kills, single-worker guard for the overlay failure). Written once, sourced by each part's scripts. |
| **Tools image** | one in-Pod image providing `tcpdump`, `ip`, `dig`, plus `ps`/`wget`/`nc` for the shared-PID and `localhost` demos. Pin the version. |
| **Namespaces** | `pause-lab` (Part 01); `netlab` (Parts 02-04): two Pods pinned to **different** nodes, left running across parts so state flows. |
| **Make targets** | `demo-net01..04` / `cleanup-net01..04`, plus `cleanup-netall` to remove everything. |
| **Scratch CNI network** | a separate bridge and a subnet that overlaps neither the node network nor the cluster's pod/service ranges; used for the by-hand CNI runs and the safe failure injections. Never the cluster's real CNI. |

## Recording Plan

Record all four parts in **one lab session** so state carries over, then cut at
the seams.

1. Part 01 (the pause container), in `pause-lab`
2. Part 02 (a Pod gets its network), creating the `netlab` Pods
3. Part 03 (crossing nodes), reusing the `netlab` Pods across two nodes
4. Part 04 (failure clinic), using the scratch network and the one reversible
   overlay failure

Each part opens with a ~20-30 s recap and ends with a one-sentence bridge to
the next. A single "complete edition" cut can be assembled later from the same
recordings with the recaps trimmed.

## Safety Rules (apply to every part)

- Kill experiments only in `pause-lab`, on a pinned worker, and the script
  refuses to act on any sandbox outside that namespace.
- Manual CNI runs only on the scratch network.
- The one real-cluster failure (UDP 8472) is applied to a single worker for
  under a minute, with a printed revert, and refuses to run elsewhere.
- No exploits: operational debugging only.

## Consolidated Verify-on-Lab List

Assumptions from the lab's known stack (K3s defaults, Ubuntu 24.04), **not yet
confirmed on the nodes**. Each part's README carries its own subset.

1. K3s CNI config and binary locations (config dir, plugin dir with a version
   hash, config filename) and the bundled plugin versions / matching
   `cniVersion`.
2. Names and defaults: bridge `cni0`, overlay `flannel.1`, UDP 8472, pod CIDR
   `10.42.0.0/16`, service CIDR `10.43.0.0/16`; masquerade chain names.
3. Where containerd creates sandbox namespaces (path from `crictl inspectp`) and
   that `nsenter` can enter it.
4. How to invoke containerd's CLI on K3s (likely via the `k3s` binary), that
   sandboxes appear in its `k8s.io` namespace, the pause image name/tag, and
   the sandbox-image setting in K3s's generated containerd config.
5. Process-tree shape (one shim per Pod, pause and app as children) and whether
   `crictl` has an events stream on this version (else use containerd's).
6. What `RESTARTS` and container status show after the **sandbox** is stopped.
7. The cAdvisor label for the sandbox series (`container=""` vs
   `container="POD"`), exact `kubelet_*` latency and `kubelet_running_*` metric
   names, and `node_network_*` device labels.
8. `tcpdump` is **not** installed by the lab's Ansible playbook; add it, and
   confirm `bridge`/`ip` from iproute2.
9. What the very first frames of a new Pod actually are (gratuitous ARP, ARP
   for the gateway, IPv6 ND if enabled). Don't promise an order in narration
   until captured.
10. Whether workloads schedule on the K3s server node, so cross-node demos use
    the intended pair of nodes.
11. **Who creates which namespace.** With containerd the runtime creates the
    sandbox's network namespace (a path under `/var/run/netns`) and the pause
    container runs inside it; IPC/UTS are created by the pause container.
    Confirm via `crictl inspectp ... runtimeSpec.linux.namespaces`. Affects the
    "shared room" visual in Part 01 and the netns narration in Part 02.
12. **Order of steps 5 and 6 of the 10-step map** (pause process start vs CNI
    ADD). The pause create event comes first, but CNI ADD may run before the
    pause process starts. Confirm with event timestamps and containerd's log
    before any visual or narration states an order.

## Cross-Series Note

Season 1 Episode 4's outro teases "what a ClusterIP actually IS" as the next
season. With four Pod-networking parts ahead of the ClusterIP episode, that
one line should become "first, how a Pod even gets an address". Not changed
yet; needs a decision.
