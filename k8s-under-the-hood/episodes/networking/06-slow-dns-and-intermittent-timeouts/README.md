# Debugging Slow DNS Lookups and Intermittent Timeouts in Kubernetes

> **Networking Arc, candidate 06.** The app works, but lookups are sometimes
> instant and sometimes stall for exactly 5 seconds. Nothing in CoreDNS looks
> wrong. We reproduce the incident safely, follow the evidence from the app
> down to the packet, and find a cause that CoreDNS's own dashboards can't see.

**Status:** Designed (nothing built yet).
**Prerequisite viewing:** [Part 03](../03-crossing-nodes-the-first-packet/README.md),
which shows a Pod's first DNS packet and the `ndots` search expansion.
**Lab:** the existing K3s lab. No rebuild, no change to cluster DNS.

---

## Can the incident avoid affecting the rest of the cluster?

**Yes.** The demo does not break the cluster's DNS. It runs a separate DNS
server and a client in their own namespace, `dns-lab`, and injects the fault
**inside the DNS server Pod's own network namespace**. A rule applied there
affects one Pod and nothing else. That namespace also belongs to the Pod's
sandbox, a callback to [Part 01](../01-the-container-you-never-created/README.md).

| Question | Answer |
|---|---|
| Shared CoreDNS in `kube-system` touched? | No |
| Node-level iptables or sysctl changed? | No |
| Other namespaces or Pods affected? | No |
| Scope of the fault | One Pod's network namespace |
| Shared change | One scrape job in `prometheus-config`, plus a Prometheus restart (brief dashboard gap). Additive and reversible |
| Elevated capability | `NET_ADMIN` on one sidecar, in `dns-lab` only |
| New external dependency | Image pulls (CoreDNS, the sidecar image, a Python slim image) |

Guardrails: the toggle scripts refuse to run unless the target namespace is
`dns-lab`, and cleanup deletes the namespace, which removes the rule with it.

---

## How it is achieved on the current lab

K3s ships CoreDNS in `kube-system`. The demo does not use or modify it.

| Piece | What it is |
|---|---|
| `dns-test` | A second CoreDNS (pinned image) with its own ConfigMap Corefile and a ClusterIP Service on port 53. Answers a few lab names (for example `shop.lab.test`) from a `hosts` block, and returns NXDOMAIN for `cluster.local` suffixes via `template`. Needs no upstream and no RBAC. Exposes metrics on 9153. |
| `fault` sidecar | In the same Pod as `dns-test`, with `NET_ADMIN`, sleeping until used. It shares the Pod's network namespace, so rules it adds affect only that Pod. A pinned image that provides `iptables` and `tcpdump`. |
| `dns-client` | A Python (standard library only) Deployment, built the way the rest of the series builds apps (a script in a ConfigMap). Resolves a list of names in a loop, records latency in a histogram, exposes `/metrics`, and logs slow lookups. Uses a glibc-based image so the resolver's timeout behaviour is the standard one. |
| Pod DNS config | `dnsPolicy: None` with `dnsConfig`: nameserver is `dns-test`'s ClusterIP, the usual search list (`dns-lab.svc.cluster.local`, `svc.cluster.local`, `cluster.local`), and `ndots:5`. Same shape as a real Pod's config; only the nameserver differs. |

---

## How the incident is produced (stages)

0. **Baseline.** Lookups take milliseconds. The metrics show query
   amplification: a name with fewer than 5 dots is first tried against every
   search suffix, and each attempt is sent for both IPv4 and IPv6, so one
   lookup becomes several queries, most answered NXDOMAIN.
1. **Intermittent timeouts.** From the sidecar, add an iptables rule in the
   DNS Pod's namespace that randomly drops a small share of incoming UDP 53
   packets (start around 5% and tune; see "Why a small loss rate" below). A
   lost query makes the client's resolver wait its 5-second default before
   retrying. Lookup latency becomes bimodal: milliseconds, or about 5 seconds.
2. **Diagnosis path (what viewers follow).**
   - The client's latency histogram shows the two-mode shape.
   - CoreDNS's own request-duration metric looks healthy. Dropped packets never
     reach it, so it can't see the problem. This is the teaching point.
   - A capture inside the DNS Pod's namespace shows queries arriving without
     replies for the dropped ones (the capture sees packets before netfilter;
     to be confirmed on the lab).
   - `iptables -L INPUT -v -n` shows the DROP rule's counters climbing: the
     root cause.
3. **Fix 1.** Remove the rule. The bimodal latency disappears.
4. **Second incident: saturation.** Give `dns-test` a very low CPU limit and
   raise the client's lookup rate. Latency rises smoothly with load, with no
   5-second cliff, and CoreDNS's request duration rises with it. Contrast the
   two latency shapes: bimodal for loss, smooth for saturation.
5. **Fix 2 and prevention.** Show `ndots:2`, or fully qualified names with a
   trailing dot, cutting the query count. Mention NodeLocal DNSCache as a note
   only (not built here).
6. **Cleanup.** Delete the `dns-lab` namespace and revert the Prometheus job.

The conntrack race behind the classic real-world 5-second delay is
timing-dependent and is not reproduced live. It is explained from the metrics
and captures, not demonstrated.

---

## Episode Structure

Each concept is explained **at the moment it is needed**, never before and
never half-way. The rule for every explainer below: a one-line definition, an
everyday analogy, a worked example from the lab, and one line on why it
matters for this incident. Nothing is used on screen before it is introduced.

| # | Phase | What happens | Concepts introduced |
|---|---|---|---|
| 1 | **Hook** | The app is healthy and dashboards are green, yet some requests stall for almost exactly 5 seconds and then succeed. | the shape of the symptom |
| 2 | **What a lookup does** | Open a Pod's `/etc/resolv.conf` and follow one lookup step by step. | Concepts 1 to 5 |
| 3 | **Meet the setup** | The client and the small DNS server in `dns-lab`, with the same DNS config shape as any Pod. | why the demo has its own DNS server |
| 4 | **Baseline, then the incident** | Healthy lookups and the query amplification, then switch the fault on. | Concept 6 (loss rate and amplification) |
| 5 | **Investigate, layer by layer** | Client latency, then CoreDNS metrics, then a capture, then firewall counters. | Concept 7 (what server metrics can't see) |
| 6 | **A second incident** | Starve the DNS server of CPU and raise the load. | Concept 8 (loss vs saturation) |
| 7 | **Fixes and checklist** | Remove the fault, cut the query count, close on a symptom-to-check table. | Concepts 9 and 10 |

---

## Concept Explainers (plain language)

### 1. What a DNS lookup is
**In one line:** turning a name like `shop.lab.test` into an IP address, by asking a DNS server.
**Analogy:** looking up a phone number in a phone book before you can call.
**On the lab:** the Pod's `/etc/resolv.conf` has a `nameserver` line: the address of the phone book it asks.
**Why it matters:** every connection starts with a lookup, so a slow lookup makes everything slow.

### 2. The three lines in `resolv.conf`
**In one line:** `nameserver` is who to ask, `search` is a list of endings to try, and `options ndots:5` is the rule for when to use them.
**Analogy:** you write "Smith" on a form; the form lists the departments to check, and a rule says when to check them.
**On the lab:** `search dns-lab.svc.cluster.local svc.cluster.local cluster.local` and `ndots:5`.
**Why it matters:** these three lines decide how many questions one lookup sends.

### 3. The `ndots` rule and search expansion
**In one line:** if a name has **fewer than 5 dots**, the resolver treats it as "short" and tries each search ending first, and only asks for the plain name last.
**Analogy:** if someone says "call Alex", you check your contacts for Alex at work, then Alex at home, and only then try the plain name.
**Worked example:** `shop.lab.test` has 2 dots, so it is tried as `shop.lab.test.dns-lab.svc.cluster.local`, then `shop.lab.test.svc.cluster.local`, then `shop.lab.test.cluster.local`, and finally `shop.lab.test`. A name ending in a dot, `shop.lab.test.`, skips the search list.
**Why 5:** so short in-cluster names like `payment` or `payment.default` work without typing the full name.
**Why it matters:** one lookup becomes several attempts, and most of them end in "no such name".

### 4. A and AAAA queries
**In one line:** the resolver asks for both the IPv4 address (A) and the IPv6 address (AAAA) of every name.
**Analogy:** asking for someone's home phone and mobile in two separate calls.
**Worked example:** 4 names (3 endings plus the plain name) times 2 record types is 8 queries for one lookup.
**Why it matters:** this doubles the queries and, as Concept 6 shows, multiplies the chance that one is lost.

### 5. UDP, timeout and retry
**In one line:** DNS queries normally travel over UDP: the sender fires the packet and hopes. If no answer arrives, the resolver waits **5 seconds** (the default) and asks again.
**Analogy:** a postcard compared with a registered letter. A postcard has no receipt, so you only learn it was lost when no reply arrives, and you decide how long to wait.
**Why it matters:** this is where the round number comes from. A 5-second stall means one query was lost and re-sent, not that something "was slow".

### 6. Why a small loss rate is enough
**In one line:** amplification multiplies loss. If each query has a chance `p` of being lost, a lookup of `n` queries stalls with probability roughly `1 - (1 - p)^n`.
**Worked example (8 queries):** at 5% loss, about 34% of lookups stall. At 20% loss, about 83% stall, which would look like "everything is slow", not intermittent.
**What we do:** start the fault at a few percent and tune until roughly one lookup in three stalls.
**Why it matters:** it shows why a tiny packet-loss problem can look like a big DNS problem once `ndots:5` multiplies the queries.

### 7. What CoreDNS can and can't see
**In one line:** CoreDNS only counts and times the queries that **reach it**.
**Analogy:** a restaurant's order count doesn't include phone calls that never connected.
**On the lab:** the dropped queries never reach CoreDNS, so its latency and error metrics look perfect while clients stall.
**Why it matters:** "CoreDNS looks healthy" does not mean DNS is healthy. You also need the client's view and the network path.

### 8. Loss vs saturation (two different shapes)
**In one line:** loss gives two groups of latency (fast, or about 5 s); saturation gives one group that drifts slower as load rises.
**Analogy:** lost letters vs a long queue at the counter. Lost letters are either on time or very late. A long queue makes everyone slower.
**On the lab:** the second incident starves the DNS server of CPU, and request duration climbs smoothly with no 5-second cliff.
**Why it matters:** the shape of the latency chart tells you which problem you have before you look anywhere else.

### 9. The conntrack race (explained, not reproduced)
**In one line:** Linux tracks even UDP "conversations" in a table. When the A and AAAA queries leave at the same instant from the same port, they can race to create the same tracking entry, and one packet can be dropped.
**Result:** a lost query, so the same 5-second stall, with no firewall rule involved.
**Honest limits:** the race is timing-dependent, and newer kernels have changes that reduce it. We haven't checked whether the lab's kernel is affected, so we explain it and don't demonstrate it.
**Why it matters:** it is the classic real-world cause of this symptom, so viewers should recognise it.

### 10. Fixes and prevention
**In one line:** reduce the number of queries (`ndots:2`, or a trailing dot on names), keep answers close (a per-node cache, called NodeLocal DNSCache), and add DNS replicas if the server is saturated.
**On the lab:** we show `ndots` and the trailing dot cutting the query count. NodeLocal DNSCache is mentioned, not built.
**Why it matters:** fewer queries means fewer chances to lose one and less load on the server.

---

## Observability

| Source | Metric | Shows |
|---|---|---|
| Client | lookup latency histogram (p50, p99), count of slow lookups | the bimodal shape |
| CoreDNS | `coredns_dns_requests_total` by type | A and AAAA per suffix: the amplification |
| CoreDNS | `coredns_dns_responses_total` by rcode | NXDOMAIN counts from search-path expansion |
| CoreDNS | `coredns_dns_request_duration_seconds` | healthy in the loss case, rising in the saturation case |
| Derived | `rate(coredns_dns_requests_total)` / `rate(client_lookups_total)` | queries per lookup |

**Prometheus change:** a `dns-lab` job in `lab/observability/prometheus.yaml`
using `kubernetes_sd_configs` (role pod), keeping `dns-lab` Pods and using the
port annotation, the same pattern as the `node-exporter` job. The existing
ClusterRole already allows listing Pods, so no RBAC change is needed.
**Apply the config and restart Prometheus before recording**, since the restart
leaves a short gap in every dashboard.

---

## Artifacts (build phase, not started)

```
episodes/networking/06-slow-dns-and-intermittent-timeouts/
├── README.md               # this design
├── narration.md, storyboard.md, lab-guide.md,
│   demo-flow-mapping.md, metadata.md
├── promql/queries.md, dashboards/*.json
├── manifests/              # namespace, dns-test + Corefile ConfigMap,
│                           # client script ConfigMap + Deployment
└── scripts/                # demo.sh, fault-on.sh, fault-off.sh,
                            # saturate.sh, cleanup.sh (all namespace-guarded)
```

Make targets: `make demo-net06` / `make cleanup-net06`.
**Shorts candidates:** "One lookup, ten queries" (the `ndots` amplification);
"Why CoreDNS looks healthy while DNS is broken" (the drop before the server).

## Verify on the Lab Before Building

Assumptions not yet confirmed on the nodes:

1. The stock CoreDNS image accepts a custom Corefile with the `hosts`,
   `template` and `prometheus` plugins.
2. `NET_ADMIN` is permitted in `dns-lab` (no Pod Security enforcement), and
   `iptables` works inside a Pod's namespace: the `statistic` match is
   available and the iptables backend matches the kernel.
3. The client image's resolver is glibc, and it waits 5 seconds by default
   before retrying.
4. `dnsPolicy: None` with `dnsConfig` applies `ndots` and the search list as
   expected, and the DNS Service's ClusterIP is known at apply time.
5. A capture inside the DNS Pod's namespace sees queries before the iptables
   drop.
6. The Prometheus restart procedure, and that a `dns-lab` job discovers the
   Pods.
7. Exact `coredns_*` metric names and labels on the pinned image.
8. kube-proxy routes UDP 53 to the `dns-test` Service normally.
9. The real number of queries per lookup (A and AAAA behaviour and the search
   list) on the chosen client image, so the worked example in Concept 6 uses
   the lab's own numbers.
10. The lab kernel version, to say honestly whether the conntrack race could
    apply (Concept 9).

## Risks and Notes

- The Prometheus restart briefly interrupts dashboards. Do it before
  recording, not during.
- Randomised loss makes the 5-second stalls probabilistic. The loss rate and
  lookup rate need tuning so the bimodal shape shows up within a minute.
- Episode length is a target to set at narration time, like the others.

---

*Designed 2026-12-08.*
