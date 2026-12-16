# Networking Arc — From Pod to Packet

> A sub-series inside Kubernetes Under the Hood. Networking is the layer most
> engineers never see move. This arc makes it move: every part follows a real
> packet or a real failure, with live captures on the lab.

**Format:** same series DNA: a mystery descended layer by layer, shown live.
Parts build on each other, from the Pod's own hidden container up to the
overlay, then a failure clinic. Each part stands alone and is ~14-21 min.

## The Opener: "From Pod Creation to First Packet" (4 parts, ~70 min)

What actually happens before a Pod can send or receive traffic? The opener
follows one Pod from `kubectl apply` to its first packet, split into four
parts so each can be found, watched and finished on its own.

| Part | Title | Length | Status |
|------|-------|--------|--------|
| 01 | **The Container You Never Created** (the pause container) | ~16 min | Built, awaiting lab run, [overview](01-the-container-you-never-created/README.md) · `make demo-net01` |
| 02 | **A Pod Gets Its Network** (CRI, CNI by hand, veth, IPAM, routes) | ~21 min | Planned, [design](02-a-pod-gets-its-network/README.md) |
| 03 | **Crossing Nodes: the Overlay and the First Packet** (VXLAN, captures, MTU, DNS) | ~19 min | Planned, [design](03-crossing-nodes-the-first-packet/README.md) |
| 04 | **The Pod Networking Failure Clinic** (failures mapped to steps, printable tree) | ~14 min | Planned, [design](04-pod-networking-failure-clinic/README.md) |

The four parts share one **10-step map** (API server to first packet) that
recurs on screen; each part covers a slice of it. A single "complete edition"
cut can be assembled later from the same recordings.

Shared helpers, the recording plan, safety rules and the consolidated
verify-on-lab list: [_shared/README.md](_shared/README.md).

## Later Candidates (from the ROADMAP)

| Ep | Title | Status |
|----|-------|--------|
| 05 | What IS a ClusterIP? (no process listens on it) | Idea |
| 06 | **Debugging Slow DNS Lookups and Intermittent Timeouts** (the 5-second DNS delay, isolated incident) | Designed, [design](06-slow-dns-and-intermittent-timeouts/README.md) |
| 07 | "Connection reset by peer", but curl works | Idea |

These come from the ROADMAP's networking season and may be reordered. The
ROADMAP's "Flannel under the hood" candidate is folded into Part 03.

---

*Arc opened 2026-12-08; restructured to four parts the same day.*
