# Security Arc — The Kernel Under Kubernetes

> A sub-series inside Kubernetes Under the Hood. Season 1 asked who kills
> pods; this arc asks what actually keeps one pod out of another, and out of
> the node. The answer is almost always the Linux kernel.

**Format:** same series DNA: a mystery descended layer by layer, shown live in
the lab. Episodes show the attack surface and the defenses, never a working
exploit.

## Lineup

| Ep | Title | Status |
|----|-------|--------|
| 01 | **Why Security of Kubernetes Comes Down to Linux Security** | Planned, design in [01-security-is-linux-security/](01-security-is-linux-security/README.md) |
| 02 | What `securityContext` actually does (candidate) | Idea |
| 03 | Anatomy of a container escape, defensively (candidate) | Idea |
| 04 | A second wall: gVisor / Kata via RuntimeClass (candidate) | Idea |
| 05 | Detecting it: runtime signals (candidate) | Idea |

Only Episode 01 is designed. Candidates 02-05 are ideas and may change.

---

*Arc opened 2026-11-30.*
