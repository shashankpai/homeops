# Networking Part 01: Demo Flow Mapping
## Narration Phase → Lab-Guide Section → Script Step

| Narration Phase | Time | Lab-Guide Section | Script step | Key artifacts |
|---|---|---|---|---|
| 1 Hook: one container, two processes | 0:00-1:00 | Section 1 Overview, Section 6 P2 (start) | demo.sh P2 (first half) | `hidden-pod.yaml`, `kubectl get pod` |
| 2 Where is it? | 1:00-3:30 | Section 5 P1, Section 6 P2 | demo.sh P1, P2 | `crictl pods` vs `crictl ps`, `k3s ctr containers ls` |
| 3 Catch it being born | 3:30-6:30 | Section 7 P3 | demo.sh P3 -> `catch-pause.sh` | `two-containers.yaml`, event stream |
| 4 Anatomy | 6:30-9:00 | Section 8 P4 | demo.sh P4 | process tree, `/proc/<pid>/root`, `crictl images` |
| 5 Shared namespaces | 9:00-11:30 | Section 9 P5 | demo.sh P5 | inode comparison, sidecar logs, `shared-pid.yaml` |
| 6 Break it | 11:30-14:00 | Section 10 P6 | demo.sh P6 | before/after snapshots; guard_namespace |
| 7 Hidden cost + failure | 14:00-15:30 | Section 11 P7, Section 12 Metrics | demo.sh P7 | cgroup scopes, dashboard `net01-pause` |
| 8 Outro | 15:30-16:00 | Section 13 Cleanup | `make cleanup-net01` | bridge to Part 02 |

## Key Demo Sections

### The creation capture (Phase 3 → P3)
`scripts/catch-pause.sh` is standalone: it deletes the Pod, starts the event
stream, creates the Pod, and prints the create events in order. Re-run it as
many times as needed for the take. The shot to hold: the first create event's
image is the pause image.

### The before/after table (Phase 6 → P6)
`snapshot` prints the sandbox id, IP, restarts, netns inode and sandbox
attempt. Capture BEFORE, AFTER-A (app killed) and AFTER-B (sandbox stopped)
and build the on-screen table from those real values.

### The safety guard (P6)
Experiment B calls `guard_namespace`, which refuses to stop any sandbox whose
namespace isn't `pause-lab`. Keep it in the edit: it shows viewers the habit.

## Notes for Video Production

- Everything runs in `pause-lab`; `cleanup-net01` removes it.
- The guided demo pauses between exercises; for recording, run exercises
  individually from the lab-guide.
- If the Pod IP is unchanged after the sandbox stop, use the netns inode and
  the sandbox attempt as the evidence and say "usually a new IP".
- Suggested shorts: (a) "Every Pod has a hidden container" (P1-P3), (b) "The
  Pod IP belongs to the sandbox, not your app" (P6).

## Quick Reference: Where Each Artifact Is Used

| Artifact | Used in |
|---|---|
| `manifests/namespace.yaml` | setup (all exercises) |
| `manifests/hidden-pod.yaml` | P2, P6, P7 |
| `manifests/two-containers.yaml` | P3, P4, P5 |
| `manifests/shared-pid.yaml` | P5 |
| `scripts/demo.sh` | the guided backbone (P1-P7) |
| `scripts/catch-pause.sh` | P3 standalone / re-take |
| `scripts/snapshot.sh` | P6: the one-line before/after snapshot (used by the demo, the lab-guide and the narration) |
| `scripts/cleanup.sh` | cleanup |
| `../_shared/lib.sh` | helpers: worker discovery, SSH wrapper, namespace guard |
| `dashboards/pause-container.json` | Phase 7 |
| `promql/queries.md` | Phase 7 |
