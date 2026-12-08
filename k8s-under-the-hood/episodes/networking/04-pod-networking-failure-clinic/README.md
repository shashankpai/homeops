# The Pod Networking Failure Clinic

> **Networking Arc, Part 04.** ~14 min.
> Every common Pod networking failure, mapped to the step in the 10-step map
> where it happens, with the evidence that proves it. Ends with a printable
> troubleshooting tree you can pin next to your terminal.

**Status:** Planned (design only: nothing built yet).
**Series:** Part 04 of 4. Uses everything from [Parts 01-03](../README.md).
Shared notes: [_shared](../_shared/README.md).
**Working title / SEO:** "Pod Stuck in ContainerCreating? Debug Kubernetes Pod Networking Step by Step"

---

## The Descent (5 phases)

| # | Phase | Time | What we show |
|---|-------|------|--------------|
| 1 | **Hook: `ContainerCreating` for 90 seconds** | 0:00-2:00 | A stuck Pod. The troubleshooting tree appears: one event line tells you which step failed. |
| 2 | **Failures mapped to steps** (safe injections) | 2:00-8:00 | Four failures shown on the scratch network: missing config, missing plugin, IPAM exhausted, bridge address conflict. Each: the error text, the step number, the command that proves it. |
| 3 | **The one real failure: the overlay** | 8:00-11:30 | Drop UDP 8472 on one worker (reversible): same-node works, cross-node dies; tcpdump shows outer packets leaving and nothing returning. |
| 4 | **Two quieter symptoms** | 11:30-12:30 | MTU (small pings work, large transfers hang) and "no internet" (NAT / default route). |
| 5 | **The printable + series recap** | 12:30-14:00 | `pod-network-troubleshooting.md`; the four parts as one map; tease the ClusterIP episode. |

## The Failure Catalog

| Failure | Step | How we show it (safely) | The evidence |
|---|---|---|---|
| `cni plugin not initialized` / no network config | 6 | scratch network with a missing or empty config | error text, and which directory the runtime watches |
| `failed to find plugin "X" in path` | 6 | scratch network naming a plugin that doesn't exist | the exact search-path list in the error |
| `no IP addresses available in range set` | 7 | scratch network on a tiny subnet (e.g. a /30), ADD repeatedly | IPAM state files; leaked leases |
| `cni0 already has an IP address different from ...` | 7 | explain (needs a changed pod CIDR); show the bridge's address vs the node's podCIDR | `ip addr show cni0` vs `kubectl get node -o jsonpath` |
| `failed to get sandbox image` | 4-5 | explain; show the sandbox-image setting (see Part 01) | `FailedCreatePodSandBox` event |
| Pod has an IP, cross-node traffic times out | 9 | **real, reversible:** temporary iptables drop of UDP 8472 on one worker | same-node OK, cross-node fails, tcpdump shows no replies |
| Large transfers hang, small pings work | 9 | explain MTU overhead; compare `flannel.1` and NIC MTUs | `ip -d link`, a don't-fragment ping sweep |
| Pod works but can't reach the internet | 9 | check masquerade rules and the node's default route | nat table rules, tcpdump on the NIC |

## The Troubleshooting Tree (the printable)

```
Pod stuck ContainerCreating?
  -> kubectl describe pod (Events): FailedCreatePodSandBox?
       -> "network plugin not ready / cni not initialized"   step 6: CNI config missing
       -> "failed to find plugin"                            step 6: binary missing
       -> "no IP addresses available"                        step 7: IPAM exhausted / leaked leases
       -> "failed to get sandbox image"                      step 4-5: sandbox image can't be pulled
       -> other: containerd log on the node, then CNI run by hand

Pod Running, has an IP, but unreachable?
  -> inside the netns: ip a / ip route                       step 7: eth0 up? default route?
  -> on the node: veth exists? bridge member?                step 7
  -> same node works, cross node doesn't?                    step 9: route to peer CIDR? FDB? UDP 8472? MTU?
  -> reaches Pods, not the internet?                         step 9: masquerade / default route
  -> reaches Pod IPs, not Services?                          kube-proxy: the ClusterIP episode
```

Takeaway artifact: `pod-network-troubleshooting.md` (the tree plus the exact
command for each branch).

## The Safety Rails

- Four of the five injected failures use the **scratch network** (own bridge,
  non-overlapping subnet, never the cluster's CNI).
- The one real-cluster failure (UDP 8472) is applied to a **single worker** for
  under a minute, with a printed revert command, and the script **refuses to
  run on any other node**.
- `cleanup.sh` always removes the iptables rule and the scratch network.
- No exploits: this is operational debugging.

## Observability

| Panel | Query idea | Shows |
|---|---|---|
| Pods stuck `ContainerCreating` | `kube_pod_container_status_waiting_reason{reason="ContainerCreating"}` | the symptom, fleet-wide |
| Pod start latency spike | kubelet pod-start duration histogram (confirm name) | the cost of each injected failure |
| Interface state | `node_network_up` for `flannel.1` | the overlay flipping during the failure |

## Artifacts

```
episodes/networking/04-pod-networking-failure-clinic/
├── README.md               # this design
├── narration.md, storyboard.md, lab-guide.md,
│   demo-flow-mapping.md, metadata.md
├── pod-network-troubleshooting.md   # the printable: failure -> step -> commands
├── promql/queries.md, dashboards/*.json
└── scripts/                # demo.sh, fail-overlay.sh (+ revert), cleanup.sh
```

Make targets: `make demo-net04` / `make cleanup-net04`.
**Shorts:** "ContainerCreating decoder" (the tree in 60 s).

## Verify on the Lab Before Building

1. The exact error strings K3s's containerd and the CNI plugins emit for each
   scratch failure (they vary by version).
2. That an iptables drop of UDP 8472 on one worker produces the expected
   same-node-OK / cross-node-dead behavior, and that the revert is clean.
3. Behavior of host-local IPAM when the range is exhausted vs when leases leak.
4. `kube_pod_container_status_waiting_reason` carries `ContainerCreating` as a
   reason on this kube-state-metrics version.

---

*Designed 2026-12-08.*
