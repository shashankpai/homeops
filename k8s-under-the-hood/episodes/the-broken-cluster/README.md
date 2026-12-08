# The Broken Cluster — A Production Postmortem

> **A 3-part mini-arc inside Kubernetes Under the Hood.**
> The ticket reads *"checkout is slow and sometimes failing."* You're on call.
> The cluster has **10 independent faults** planted in a realistic app. We
> debug them live, one at a time, the way a senior SRE would — then write the
> blameless postmortem.

**Format:** integration capstone. Season 1 and the Observability arc teach the
individual tools; this arc uses them together, under pressure, on everyday
failures.

**Challenge mode:** viewers can run the broken cluster themselves
(`make break-pm01`), **pause the video and fix it first**, check their
progress (`make grade-pm01`), and only then watch the fix.

**Status:** Planned (design locked: 3-part mini-arc + challenge mode).

---

## The Lineup

| Part | Title | Theme | Faults | Target |
|------|-------|-------|--------|--------|
| 01 | **The App Won't Start** | Deploy-time failures | F1 ImagePullBackOff · F2 CrashLoopBackOff · F3 Pending · F10 bad rollout | ~22 min |
| 02 | **It's Running, But Wrong** | Runtime failures | F4 no endpoints · F5 readiness probe · F6 OOMKilled | ~22 min |
| 03 | **The Platform Fights Back** | Networking, storage, access | F7 NetworkPolicy/DNS · F8 PVC Pending · F9 RBAC forbidden | ~22 min |

Part 03 ends by publishing the **combined blameless postmortem** (timeline,
root causes, contributing factors, action items).

---

## The Fault Catalog

| # | Symptom the viewer sees | Real cause | What it teaches |
|---|---|---|---|
| F1 | `ImagePullBackOff` | typo in image tag, or missing pull secret | events are the first place to look |
| F2 | `CrashLoopBackOff` | missing ConfigMap key / bad env var | `logs --previous`; config vs. code |
| F3 | Pod stuck `Pending` | requests too large, `nodeSelector` typo, or a taint | scheduler events, `describe node` |
| F4 | Service exists but returns nothing | selector/label mismatch, so **no endpoints** | `kubectl get endpoints` |
| F5 | Pod `Running` but `0/1` Ready | readiness probe on the wrong port/path | probes vs. traffic |
| F6 | Pod restarts every few hours | OOMKilled (Season 1 callback) | the Ep 3 runbook, applied |
| F7 | In-cluster calls time out | NetworkPolicy blocking traffic, or DNS | testing connectivity from inside a pod |
| F8 | PVC stuck `Pending` | wrong StorageClass | the storage chain |
| F9 | App can't call the API | ServiceAccount lacks RBAC (`forbidden`) | `kubectl auth can-i` |
| F10 | Everything broke after a deploy | bad rollout | `rollout history` / `rollout undo` |

**Layering rule:** faults are ordered so that fixing one **exposes the next**,
the way real incidents peel like an onion. A pod that finally pulls its image
(F1) then crashes on config (F2), then sits unready (F5).

---

## The Debugging Loop (the method every fault gets)

```
SYMPTOM → TRIAGE (30s) → HYPOTHESIS → EVIDENCE → ROOT CAUSE → FIX → VERIFY → PREVENT
```

- **Triage first:** reuse the Episode 3 fork (which family of failure is this?)
- **One hypothesis at a time:** say it out loud, then run the command that
  could prove it wrong
- **Verify with observability:** confirm in Grafana *and* kubectl, not just by
  seeing a pod go green
- **Prevent:** each fix ends with the guardrail that would have caught it
  (alert, probe, policy, CI check)

---

## Challenge Mode (design)

| Command | Purpose |
|---|---|
| `make break-pmNN` | plants that part's faults in an isolated namespace |
| `make grade-pmNN` | checks which faults are fixed (readiness, endpoints, restarts) without revealing the fix |
| `make reset-pm` | removes the broken stack and returns the lab to clean |

- **Answer key** lives in `answers/` per part (`fix-guide.md`), clearly marked
  as spoilers. The README of each part tells viewers when to stop reading.
- Grading is behavioral (e.g. "frontend Deployment Available", "checkout
  Service has endpoints"), so any valid fix passes, not just ours.
- Everything is isolated in per-part namespaces, so `reset-pm` never touches
  Season 1 or the observability stack.

---

## The Shared App

A small three-tier "checkout" stack built from stdlib-only Python ConfigMaps
(the same pattern as payment-service, so nothing needs building):

```
frontend  →  checkout-api  →  payment-service (reused from Episode 1)
```

Faults are injected by manifest variants, so "broken" and "fixed" are the same
app with different YAML. Faults F3 and F6 reuse existing workloads.

---

## Lab Constraints

- **No Ingress:** the lab disables Traefik, so service-level faults (F4, F5)
  cover that ground.
- **No Alertmanager yet:** that's Observability Ep 05, so detection is by
  dashboard, not paging. Part 01's dashboard shows pod status reasons,
  endpoints and restarts.
- **Verify before building F7/F8:** confirm NetworkPolicy enforcement and the
  default StorageClass behave as assumed on this K3s version.

---

## Episode Template

Every part follows the series artifact package:

```
episodes/the-broken-cluster/NN-title/
├── README.md               # overview, status, "stop reading here" spoiler note
├── narration.md            # timestamped narration
├── storyboard.md
├── lab-guide.md            # guided vs manual, per-fault sections, troubleshooting
├── demo-flow-mapping.md
├── metadata.md
├── manifests/              # broken variants (one per fault)
├── answers/fix-guide.md    # spoilers: the answer key
├── promql/queries.md
├── dashboards/*.json
└── scripts/break.sh, grade.sh, cleanup.sh
```

The arc also ships one shared file: `postmortem-template.md`, a blameless
postmortem template the viewer can reuse (the arc's takeaway artifact).

---

## Where It Sits in the Series

The capstone **after Season 3** (CrashLoopBackOff, Probes, Pending). Those
episodes deep-dive F2, F5 and F3 individually; this arc ties them together.
If the order is ever flipped, the deep dives should reference this arc.

---

*Arc designed 2026-11-30.*
