# A Pod Gets Its Network

> **Networking Arc, Part 02.** ~21 min.
> Before the first packet, Kubernetes performs a chain of networking
> operations nobody sees. We follow them from "Pod scheduled" to "Pod has an
> IP and can talk to its neighbor": the CRI call, the network namespace, the
> **CNI plugin run by hand**, the veth pair, IPAM and routes.

**Status:** Planned (design only: nothing built yet).
**Series:** Part 02 of 4. Builds on [Part 01](../01-the-container-you-never-created/README.md)
(the pause container). Shared notes: [_shared](../_shared/README.md).
**Working title / SEO:** "Kubernetes CNI Explained: What Happens When a Pod Gets Its IP"

---

## The Spine: the 10-Step Map

Recurs on screen in every part, with the current step highlighted.

```
 1  API server stores the Pod; scheduler binds it to a node (no networking yet)
 2  kubelet on that node notices; SyncPod begins
 3  kubelet -> CRI (containerd): RunPodSandbox
 4  containerd creates the sandbox's network namespace (only `lo`)
 5  the pause container starts and holds the namespaces open
 6  containerd calls the CNI plugin: ADD  (flannel -> bridge -> host-local)
 7  CNI builds the plumbing: veth pair, bridge port, IP from IPAM, routes
 8  sandbox ready: IP reported; kubelet starts app containers INTO the netns
 9  node-level reachability: route to peer pod CIDRs, VXLAN device, FDB, NAT
10  the first packet: ARP for the gateway, then DNS, then your app
```

This part covers steps **1-3, 6-8** and the first same-node packet (step 10a).
Steps 4-5 are Part 01; step 9 and 10b are Part 03.

## The Descent (7 phases)

| # | Phase | Time | What we show |
|---|-------|------|--------------|
| 1 | **Hook + recap of Part 01** | 0:00-1:30 | A Pod's namespace exists, held open by pause, but holds only a down `lo`. Who gives it an IP? |
| 2 | **The 10-step map** | 1:30-3:30 | The spine diagram; the two halves: "a Pod gets an identity" (1-8) and "becomes reachable" (9-10). |
| 3 | **API -> kubelet -> CRI** (steps 1-3) | 3:30-6:00 | Events timeline, `crictl pods`. What success looks like: no event mentions the sandbox. Failures name it. |
| 4 | **CNI is an executable** (step 6) | 6:00-13:00 | Where the config and binaries live. How flannel delegates to bridge and host-local. Then **run the CNI by hand**: ADD, inspect, DEL, against a scratch namespace on a throwaway network. |
| 5 | **What ADD built** (step 7) | 13:00-18:00 | `ip monitor` while a Pod starts: the veth appears, one end moves into the namespace as `eth0`, the other joins the bridge. IPAM state files. The "which veth is this Pod?" ifindex trick. Routes inside the Pod. |
| 6 | **First packet, same node** (step 10a) | 18:00-20:30 | tcpdump on the veth and the bridge. The very first frames a new Pod emits. Pod to Pod across the bridge: pure L2. |
| 7 | **Outro + bridge** | 20:30-21:00 | "Same node works. Now the other node: Part 03." |

---

## The Demos

### Demo A: "A Pod's network, by hand" (the centerpiece)

Run the CNI plugin manually against a scratch namespace and a **separate
throwaway network** (its own bridge, and a subnet that overlaps neither the
node network nor the cluster's pod/service ranges), so the real cluster is
never touched. Sketch (validate versions and paths on the lab):

```bash
sudo ip netns add demo
# demo.conf: {"cniVersion":"<match bundled plugins>","name":"demo-net",
#   "type":"bridge","bridge":"demo0","isGateway":true,"ipMasq":false,
#   "ipam":{"type":"host-local","subnet":"10.99.0.0/24"}}
sudo CNI_COMMAND=ADD CNI_CONTAINERID=demo1 CNI_NETNS=/var/run/netns/demo \
     CNI_IFNAME=eth0 CNI_PATH=<cni-bin-dir> <cni-bin-dir>/bridge < demo.conf
# -> JSON result with the assigned IP; inspect with: ip netns exec demo ip a
sudo CNI_COMMAND=DEL ... # same env: plumbing and IPAM lease are removed
```

Viewers see the **naked** namespace (only a down `lo`), the result of ADD, then
DEL cleaning it up. The "aha": CNI is environment variables in, JSON out.
There is no magic.

### Demo B: live watch with `ip monitor`

Start `ip -ts monitor link address route neigh` on the node, then create a Pod.
The veth's birth, the address assignment and the neighbor entries scroll by
with timestamps.

### Demo C: which veth is this Pod?

`cat /sys/class/net/eth0/iflink` inside the Pod gives the host-side ifindex;
`ip link` on the node shows it, with the `@ifN` peer notation. A trick every
debugger needs.

---

## Observability

**Confirm metric names on the lab's Kubernetes version.**

| Panel | Query idea | Shows |
|---|---|---|
| Sandbox creation latency | kubelet run-podsandbox duration histogram (confirm name) | steps 3-6 cost; spikes when the CNI is slow |
| Pod start latency | kubelet pod-start duration histogram (confirm name) | end-to-end startup |
| veth count vs running Pods | `count(node_network_up{device=~"veth.*"})` vs `kubelet_running_pods` | plumbing matches Pods; drift means leaked plumbing |

Contrast shot: **host-network Pods skip the CNI.** node-exporter runs with
`hostNetwork`; its "Pod IP" is the node IP and it has no veth.

## Artifacts

```
episodes/networking/02-a-pod-gets-its-network/
├── README.md               # this design
├── narration.md, storyboard.md, lab-guide.md,
│   demo-flow-mapping.md, metadata.md
├── promql/queries.md, dashboards/*.json
├── manifests/              # probe Pods (tools image), scratch CNI config
└── scripts/                # demo.sh, cni-by-hand.sh (self-cleaning), capture.sh, cleanup.sh
```

Make targets: `make demo-net02` / `make cleanup-net02`.
**Shorts:** "CNI is just an executable" (Demo A in 60 s).

## Verify on the Lab Before Building

1. K3s CNI config and binary locations (config dir, plugin dir with a version
   hash, config filename) and bundled plugin versions / matching `cniVersion`.
2. Names and defaults: `cni0`, pod CIDR `10.42.0.0/16` (K3s defaults).
3. Where containerd creates sandbox namespaces (the path from `crictl inspectp`)
   and that `nsenter` can enter it.
4. `tcpdump` is **not** installed by the lab's Ansible playbook; add it, and
   confirm `bridge`/`ip` from iproute2.
5. What the very first frames of a new Pod actually are (gratuitous ARP, ARP
   for the gateway, IPv6 ND if enabled). Don't promise an order until captured.
6. Kubelet latency metric names and `node_network_*` device labels.

---

*Designed 2026-12-08.*
