# Crossing Nodes: the Overlay and the First Packet

> **Networking Arc, Part 03.** ~19 min.
> A Pod has an IP and can talk to its neighbor on the same node. What has to be
> true for it to reach a Pod on **another** node? We follow one packet across
> the overlay with live captures, then look at its first real application
> traffic: a DNS query.

**Status:** Planned (design only: nothing built yet).
**Series:** Part 03 of 4. Builds on [Part 02](../02-a-pod-gets-its-network/README.md).
Shared notes: [_shared](../_shared/README.md).
**Lab:** the lab doesn't override flannel (only Traefik is disabled), so it
runs K3s defaults: flannel, VXLAN backend.
**Working title / SEO:** "Kubernetes Pod-to-Pod Across Nodes: Flannel VXLAN Explained (with Packet Captures)"

---

Covers steps **9-10** of the 10-step map (see [Part 02](../02-a-pod-gets-its-network/README.md)
for the full diagram).

## The Descent (6 phases)

| # | Phase | Time | What we show |
|---|-------|------|--------------|
| 1 | **Hook + recap** | 0:00-1:00 | Same-node works because the bridge is a switch. A Pod on another node has a different subnet. How does the packet get there? |
| 2 | **The node's view** (step 9) | 1:00-6:00 | `ip route`: a route to each peer node's pod CIDR via `flannel.1`. The VXLAN device's details (VNI, UDP port). FDB entries (peer VTEP MAC to node IP) and neighbor entries on `flannel.1`. |
| 3 | **One ping, four capture points** | 6:00-12:00 | The same ping captured at the Pod's veth, on `flannel.1`, and on both nodes' physical NICs. Opened in Wireshark: the **outer** packet (node IP to node IP, UDP 8472, VXLAN header) *containing* the inner packet. |
| 4 | **MTU and masquerade** | 12:00-15:00 | The VXLAN overhead and why `flannel.1`'s MTU is smaller than the NIC's. Masquerade (NAT) for traffic leaving the cluster; why a Pod can reach the internet without a public IP. |
| 5 | **The first application packet: DNS** (step 10b) | 15:00-17:30 | The Pod's `resolv.conf`; the DNS query seen on the veth with a **Service IP** as its destination. Tease: "no process listens on that address", the ClusterIP episode. |
| 6 | **Metrics and outro** | 17:30-19:00 | The overlay in dashboards; bridge to the failure clinic: "what breaks, and how do you find it?" |

### The signature visual: one ping, four capture points

A ping from a Pod on node A to a Pod on node B, captured at each hop:

| Capture point | What you see |
|---|---|
| Pod's veth on node A | inner packet only: Pod IP -> Pod IP |
| `flannel.1` on node A | the same inner packet, entering the VXLAN device |
| node A's physical NIC | **outer** wrapper: node IP -> node IP, UDP 8472, VXLAN header, *containing* the inner packet |
| node B's physical NIC | the same outer packet arriving; then the inner packet on node B's `flannel.1` and bridge |

Captures are written to `.pcap` files and opened in Wireshark on the
presenter's machine, whose VXLAN dissector shows the nesting directly. The pcaps
ship in the repo so viewers can open them without running the lab.

### Demos

- **Demo 1, the node's view:** `ip route`, `ip -d link show flannel.1`,
  `bridge fdb show dev flannel.1`, `ip neigh show dev flannel.1`.
- **Demo 2, the four-point capture:** `capture.sh` starts tcpdump at all four
  points (two nodes), runs the ping, stops, and writes the pcaps.
- **Demo 3, MTU:** compare `flannel.1`'s MTU with the NIC's, then a
  don't-fragment ping sweep to find the real path MTU.
- **Demo 4, the first DNS packet:** tcpdump on the veth for the new Pod's first
  lookup; show the `ndots` and search-path expansion in `resolv.conf`.

---

## Observability

**Confirm metric and label names on the lab.**

| Panel | Query idea | Shows |
|---|---|---|
| Overlay traffic | `rate(node_network_transmit_bytes_total{device="flannel.1"}[1m])` | cross-node traffic only; same-node stays on the bridge |
| Interface state and MTU | `node_network_up`, `node_network_mtu_bytes` for `flannel.1`, `cni0` | the overlay device's health and the MTU math |
| Physical NIC split | per-NIC transmit rate during the ping | the encapsulated traffic leaving the node |

## Artifacts

```
episodes/networking/03-crossing-nodes-the-first-packet/
├── README.md               # this design
├── narration.md, storyboard.md, lab-guide.md,
│   demo-flow-mapping.md, metadata.md
├── captures/               # the pcaps (open in Wireshark)
├── promql/queries.md, dashboards/*.json
├── manifests/              # two probe Pods pinned to different nodes
└── scripts/                # demo.sh, capture.sh, cleanup.sh
```

Make targets: `make demo-net03` / `make cleanup-net03`.
**Shorts:** "One ping, four capture points" (the nested-packet reveal in 60 s).

## Verify on the Lab Before Building

1. Names and defaults: `flannel.1`, UDP 8472, service CIDR `10.43.0.0/16`, and
   the masquerade chain names K3s's flannel installs.
2. Whether workloads schedule on the K3s server node, so the cross-node demo
   uses the intended pair of nodes.
3. `tcpdump` on the nodes (not installed by the lab's playbook) and a tools
   image with `tcpdump`, `ip`, `dig` for the in-Pod views.
4. That Wireshark's VXLAN dissector decodes the captures as expected.
5. The actual MTU values on this lab (NIC vs `flannel.1`).
6. Exact `node_network_*` device labels on the lab's node-exporter.

---

*Designed 2026-12-08.*
