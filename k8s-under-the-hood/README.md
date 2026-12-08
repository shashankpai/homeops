# Kubernetes Under the Hood + Observability Lab Series

A practical, demo-driven YouTube series that takes real Kubernetes failures, reproduces them in a lab, explains what happens underneath, observes them with Prometheus/Grafana, troubleshoots them, fixes them, and teaches the lessons.

**Goal**: Not generic Kubernetes tutorials. Real SRE/platform-engineering investigations.

---

## Quick Start

### Prerequisites

On your Mac, ensure you have:
- `terraform` (v1.5+)
- `ansible` (v2.10+)
- `kubectl` (v1.36+)
- `jq`
- SSH keys (or generate new ones)

See `docs/prerequisites.md` for detailed setup.

### Set up the lab (one-time)

```bash
# Clone this repo
cd /Users/Shashank.Pai/Proxmox/homeops/k8s-under-the-hood

# Configure Proxmox credentials
export PM_API_TOKEN_ID="your-token-id"
export PM_API_TOKEN_SECRET="your-token-secret"
# OR create ~/.proxmox-env with the above

# Provision VMs, install K3s, deploy observability
make setup

# Verify everything is healthy
make verify
```

This creates:
- 3 Ubuntu VMs on Proxmox, distributed across 3 physical hosts
  (master on pve4/.47, workers on pve2/.87 and pve3/.25 — no VMs on pve/.48)
- MinIO LXC container (S3-compatible state backend) on master
- K3s cluster (v1.36.3+k3s1)
- Prometheus + Grafana + node-exporter + kube-state-metrics
- kubeconfig at `~/.kube/config-k8suth`

> **Note**: One Proxmox API token (created at the Datacenter level) manages
> the entire cluster — see `docs/prerequisites.md` for creation commands.
> VMs are created from the official Ubuntu 24.04 cloud image, downloaded
> directly to each target node by Terraform (no template VM needed).

### Run Episode 1 — OOMKilled

```bash
# Deploy the demo workload and trigger OOMKill
make demo-ep01

# This will:
# 1. Deploy ShopNow Payment Service (memory-hungry variant)
# 2. Trigger OOM by allocating memory beyond the cgroup limit
# 3. Show the pod being OOMKilled
# 4. Run investigation commands across all 5 layers
# 5. Display Grafana dashboard with the OOM event
```

### Run Episode 2 — OOMKilled vs Evicted

```bash
# One-time: configure the eviction threshold on a worker
# (see episodes/02-oomkilled-vs-evicted/lab-guide.md section 5)

# Deploy BestEffort memory hogs and trigger a node-pressure eviction
make demo-ep02

# Delete the eviction-demo workloads (payment-service + lab stay up)
make cleanup-ep02
```

### Run Episode 3 — The Diagnosis Runbook

```bash
# Stage both victims (OOMKilled + CrashLoop) and walk the 4-layer runbook
make demo-ep03

# Delete the CrashLoop contrast pod (payment-service stays up)
make cleanup-ep03
```

### Run Episode 4 — Prevention (Season Finale)

```bash
# The full fix arc: kill -> fork -> anti-pattern -> app fix -> right-size
# -> 90% alert firing live. Alert rules ship with the lab's Prometheus.
make demo-ep04

# Delete the right-sized variant (payment-service stays up)
make cleanup-ep04
```

### Clean up the episode (keep lab running)

```bash
make cleanup-ep01

# This deletes the demo workloads but keeps the lab and observability stack running
# Ready for the next episode
```

### Destroy the entire lab

```bash
make teardown

# This destroys all VMs and cleans up Terraform state
```

---

## Series Structure

### Season 1 — Kubernetes Resource & Failure Internals

| Episode | Topic | Status |
|---------|-------|--------|
| 1 | What REALLY happens when Kubernetes OOMKills a Pod? | In Progress |
| 2 | OOMKilled vs Evicted — They Are NOT the Same | In Progress |
| 3 | How do you actually diagnose an OOMKilled Pod? | In Progress — [runbook](episodes/03-diagnosing-oomkilled/runbook.md) |
| 4 | How do you prevent Kubernetes OOMKills? | In Progress — [checklist](episodes/04-preventing-oomkills/prevention-checklist.md) |

### Season 2 — CPU & Resource Behavior

| Episode | Topic | Status |
|---------|-------|--------|
| 5 | CPU throttling — why your Pod is slow even when CPU isn't 100% | Planned |
| 6 | Requests vs Limits — what Kubernetes REALLY does with them | Planned |
| 7 | Kubernetes QoS Classes — Guaranteed, Burstable and BestEffort | Planned |

### Season 3 — Kubernetes Failure Modes

| Episode | Topic | Status |
|---------|-------|--------|
| 8 | CrashLoopBackOff — Kubernetes isn't broken | Planned |
| 9 | Kubernetes Probes — how a healthy container gets restarted | Planned |
| 10 | Pod Pending — why Kubernetes refuses to schedule your Pod | Planned |

### Observability Arc — The Monitor Under the Hood (in production)

A 9-episode sub-series on the monitoring stack itself: foundations for
newcomers (the pipeline, the four observers, monitoring with intent), then
the war stories (cardinality explosion, the alert nobody saw, the dead
man's switch, graph holes, source disagreement, the average lie).

| Ep | Topic | Status |
|----|-------|--------|
| 01 | The Life of a Metric — from kernel to pixel | In Progress |
| 02 | The Four Observers — who measures what | Planned |
| 03 | Monitoring With Intent — golden signals | Planned |
| 04 | Cardinality Explosion | Planned |
| 05 | The Alert Nobody Saw | Planned |
| 06 | The Dead Man's Switch | Planned |
| 07 | Why Your Graph Has Holes | Planned |
| 08 | Three Numbers, One Pod | Planned |
| 09 | The Average Lie | Planned |

Full lineup, durations, payoff map and backlog: [episodes/observability/README.md](episodes/observability/README.md) · `make demo-obs01`

### The Broken Cluster — A Production Postmortem (planned capstone)

A 3-part mini-arc: the ticket says *"checkout is slow and sometimes failing"*
and the cluster has 10 independent, layered faults. We debug them one by one
like a senior SRE, then write the blameless postmortem. Includes **challenge
mode** so viewers can break the cluster themselves and try to fix it first.

| Part | Topic | Status |
|------|-------|--------|
| 01 | The App Won't Start — deploy-time failures | Planned |
| 02 | It's Running, But Wrong — runtime failures | Planned |
| 03 | The Platform Fights Back — network, storage, access | Planned |

Design, fault catalog and challenge-mode plan: [episodes/the-broken-cluster/README.md](episodes/the-broken-cluster/README.md)

### Security Arc — The Kernel Under Kubernetes (planned)

A container is an ordinary Linux process wearing namespaces, cgroups,
capabilities, seccomp filters and masked paths, all sharing one kernel. The
arc looks beneath Kubernetes to show what a container can see, change and
reach. Shows the attack surface and the defenses, never a working exploit.

| Ep | Topic | Status |
|----|-------|--------|
| 01 | Why Security of Kubernetes Comes Down to Linux Security | Planned (design done) |

Arc overview: [episodes/security/README.md](episodes/security/README.md) · Episode design: [episodes/security/01-security-is-linux-security/README.md](episodes/security/01-security-is-linux-security/README.md)

### Networking Arc — From Pod to Packet (planned)

What actually happens before a Pod can send or receive traffic? The arc
follows real packets and real failures with live captures on the lab, and
builds from the Pod's own network up to Services, DNS and failure modes.

| Ep | Topic | Status |
|----|-------|--------|
| 01 | The Container You Never Created (the pause container) | Built, awaiting lab run · `make demo-net01` |
| 02 | A Pod Gets Its Network (CRI, CNI by hand, veth, IPAM) | Planned (design done) |
| 03 | Crossing Nodes: the Overlay and the First Packet | Planned (design done) |
| 04 | The Pod Networking Failure Clinic | Planned (design done) |

The opener, "From Pod Creation to First Packet", is four standalone parts
(~14-21 min each). Arc overview and part designs: [episodes/networking/README.md](episodes/networking/README.md)

> Beyond Season 3: candidate future seasons (networking, storage, control
> plane, failure cascades) are captured in [ROADMAP.md](ROADMAP.md).

---

## Lab Architecture

```
┌─────────────────────────────────────────────────────────────┐
│              Proxmox Cluster (4 nodes)                      │
│                                                             │
│  pve (192.168.1.48) — main node — NO LAB VMs              │
│  (serves the cluster API endpoint :8006 only)             │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐ │
│  │  pve4 (192.168.1.47, 16GB)                            │ │
│  │  └─ Master (192.168.1.81) — 2 vCPU, 6GB RAM          │ │
│  │     └─ K3s server (control plane + etcd)             │ │
│  └───────────────────────────────────────────────────────┘ │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐ │
│  │  pve2 (192.168.1.87, 8GB)                             │ │
│  │  └─ Worker 1 (192.168.1.82) — 2 vCPU, 4GB RAM        │ │
│  │     └─ K3s agent (demo workloads)                    │ │
│  └───────────────────────────────────────────────────────┘ │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐ │
│  │  pve3 (192.168.1.25, 8GB)                             │ │
│  │  └─ Worker 2 (192.168.1.83) — 2 vCPU, 4GB RAM        │ │
│  │     └─ K3s agent                                      │ │
│  └───────────────────────────────────────────────────────┘ │
│                                                             │
│  K3s nodes communicate over the home network                │
│  (192.168.1.0/24). Ubuntu 24.04 cloud images are           │
│  downloaded directly to each target node by Terraform.     │
│                                                             │
│  Observability Stack (monitoring namespace, in-cluster)   │
│  ├─ Prometheus (scrapes kubelet, cAdvisor, etc)            │
│  ├─ Grafana (dashboards)                                   │
│  ├─ node-exporter (DaemonSet)                              │
│  └─ kube-state-metrics (pod/deployment metrics)            │
│                                                             │
│  Demo Workload (default namespace)                          │
│  └─ ShopNow Payment Service (per-episode)                   │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## Investigation Workflow

Every episode follows this pattern:

```
REAL PROBLEM
     ↓
REPRODUCE IT
     ↓
WHAT DOES KUBERNETES SHOW?
     ↓
WHAT IS HAPPENING UNDER THE HOOD?
     ↓
WHAT DO LINUX / KERNEL / CONTAINER RUNTIME DO?
     ↓
WHAT DO METRICS SHOW?
     ↓
HOW DO WE INVESTIGATE?
     ↓
ROOT CAUSE
     ↓
FIX
     ↓
VERIFY
     ↓
PREVENT
```

---

## File Structure

```
k8s-under-the-hood/
├── README.md                          # This file
├── Makefile                           # Orchestration targets
│
├── lab/                               # Reusable infrastructure
│   ├── terraform/                     # Proxmox VM provisioning
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   ├── outputs.tf
│   │   └── cloud-init.yaml
│   │
│   ├── ansible/                       # K3s installation
│   │   ├── k3s-cluster.yml
│   │   ├── inventory.ini.tpl
│   │   ├── group_vars/all.yml
│   │   └── requirements.yml
│   │
│   ├── observability/                 # Prometheus, Grafana, etc
│   │   ├── namespace.yaml
│   │   ├── prometheus.yaml
│   │   ├── grafana.yaml
│   │   ├── node-exporter.yaml
│   │   ├── kube-state-metrics.yaml
│   │   └── dashboards/
│   │       └── oom-investigation.json
│   │
│   └── scripts/                       # Lab setup/teardown
│       ├── setup.sh
│       ├── teardown.sh
│       └── verify.sh
│
├── episodes/
│   └── 01-oom-killed/                 # Episode 1: OOMKilled
│       ├── README.md
│       ├── manifests/
│       │   ├── payment-service.yaml
│       │   ├── payment-service-oom.yaml
│       │   └── payment-service-fixed.yaml
│       ├── scripts/
│       │   ├── demo.sh
│       │   ├── trigger-oom.sh
│       │   ├── investigate.sh
│       │   └── cleanup.sh
│       ├── promql/
│       │   └── queries.md
│       ├── dashboards/
│       │   └── oom-investigation.json
│       ├── troubleshooting.md
│       └── content/
│           ├── short-form-script.md
│           ├── long-form-outline.md
│           └── shot-list.md
│
└── docs/
    ├── prerequisites.md
    └── architecture.md
```

---

## Accessing the Lab

### SSH to VMs

```bash
# Master
ssh -i lab/ssh/id_rsa ubuntu@192.168.1.81

# Worker 1
ssh -i lab/ssh/id_rsa ubuntu@192.168.1.82

# Worker 2
ssh -i lab/ssh/id_rsa ubuntu@192.168.1.83
```

### Kubernetes

```bash
export KUBECONFIG=~/.kube/config-k8suth
kubectl get nodes
kubectl get pods -A
```

### Prometheus

```bash
kubectl port-forward -n monitoring svc/prometheus 9090:9090
# Open http://localhost:9090
```

### Grafana

```bash
kubectl port-forward -n monitoring svc/grafana 3000:3000
# Open http://localhost:3000
# Login: admin / admin
```

---

## Troubleshooting

See `docs/troubleshooting.md` for common issues and solutions.

---

## References

- **K3s**: https://docs.k3s.io/
- **Kubernetes**: https://kubernetes.io/docs/
- **Prometheus**: https://prometheus.io/docs/
- **Grafana**: https://grafana.com/docs/
- **cAdvisor**: https://github.com/google/cadvisor

---

## License

This project is provided as-is for educational purposes.
