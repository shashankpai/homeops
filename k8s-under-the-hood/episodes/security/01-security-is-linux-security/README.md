# Why Security of Kubernetes Comes Down to Linux Security

> **Security Arc, Episode 01 (flagship).**
> A container is not a thing the kernel knows about. It is an ordinary Linux
> process wearing namespaces, cgroups, capabilities, seccomp filters and
> masked paths, all sharing **one** kernel with every other pod on the node.
> We look beneath Kubernetes, into that kernel, and see what a container can
> actually see, change, and reach.

**Status:** Planned (design only: nothing built yet).
**Target length:** ~35 min as one flagship; the midpoint (after Phase 6) is a
clean split into two ~17 min parts if retention data says to.
**Safety line:** this episode shows the **attack surface and the defenses**,
never a working exploit. Real CVEs are used to classify *where* a defense
failed, not to demonstrate how.

---

## The Thesis

Most container-escape vulnerabilities are not "Kubernetes bugs." They are
Linux bugs (or container-runtime bugs) reached **from inside** a container.
Every Kubernetes security control (`securityContext`, Pod Security Admission,
seccomp profiles) is ultimately a way of narrowing what a process may ask
**one shared kernel** to do. Understand the kernel features and you can reason
about any Kubernetes security setting from first principles.

## The Descent

Same series DNA: a mystery followed layer by layer. Here the mystery is
*"what is a container, really, and what stops it from touching the host?"*

| # | Phase | Time | What we show |
|---|-------|------|--------------|
| 1 | **Hook: one kernel** | 0:00-1:30 | `uname -r` inside an unprivileged pod equals the node's kernel. No VM boundary. |
| 2 | **History** | 1:30-5:00 | chroot (1979) → FreeBSD jails (2000) → Solaris Zones (2004) → cgroups (2006-08) → namespaces (2002-2013) → LXC (2008) → Docker (2013) → OCI (2015) → Kubernetes. Containers were assembled from kernel features, not invented. |
| 3 | **There is no container** | 5:00-7:30 | On the node, find the container's process in `/proc`: it is just a process. |
| 4 | **Namespaces** | 7:30-12:00 | The 8 kinds, what each isolates, and what is *out of scope* (the kernel itself, keyrings, parts of `/proc` and `/sys`). Demo: `/proc/self/ns` inodes inside vs. on the node. |
| 5 | **cgroups** | 12:00-15:30 | Limit resources (Season 1 callback), but do **not** hide them: `free` and `/proc/meminfo` inside a 128Mi pod show the host's memory. Limit ≠ isolation. |
| 6 | **Processes and capabilities** | 15:30-19:00 | PID namespace view vs. `hostPID`; decode `CapEff`; `no_new_privs`. What "root in a container" actually means. |
| 7 | **Devices** | 19:00-21:00 | A minimal `/dev` in a normal pod vs. host block devices in a privileged pod; the device allowlist. |
| 8 | **System calls** | 21:00-24:00 | `Seccomp:` mode in `/proc/self/status` (RuntimeDefault vs. Unconfined); the syscall surface as attack surface. |
| 9 | **OCI runtime masks** | 24:00-27:00 | Read the runtime spec (`crictl inspect`): `maskedPaths` and `readonlyPaths`; how `/proc/kcore`, `/sys/firmware` etc. are hidden. |
| 10 | **Real CVEs through this lens** | 27:00-31:00 | Classify: runtime bug vs. config bug vs. kernel bug, and which control (if any) helps. |
| 11 | **The hardening map** | 31:00-34:00 | Each `securityContext` field → the kernel feature it flips. Node kernel versions on a dashboard. |
| 12 | **Outro** | 34:00-35:00 | Where the boundary stops, and what a second wall (sandboxed runtimes) buys. |

### Phase 10: the CVE classification (defensive framing)

| CVE | Class | What it teaches |
|---|---|---|
| CVE-2019-5736 (runc `/proc/self/exe` overwrite) | **Runtime bug** | the runtime itself is part of your trusted base |
| CVE-2024-21626 (runc fd leak, "Leaky Vessels") | **Runtime bug** | image/`WORKDIR` input reached a leaked host fd |
| CVE-2022-0492 (cgroup v1 `release_agent`) | **Kernel feature + capability** | a kernel feature reachable with a capability you may not have needed |
| CVE-2022-0847 (Dirty Pipe) | **Pure kernel bug** | no `securityContext` field blocks it; only a patched node does |
| CVE-2016-5195 (Dirty COW) | **Pure kernel bug** | the historical proof that the shared kernel is the boundary |

> **Verify every row against the vendor advisories before recording**, and
> state affected versions exactly. The narration should say what each CVE
> bypassed, not how to reproduce it.

---

## The Demo (unprivileged pod, plus contrast pods)

All pods live in one namespace and are pinned to a single worker.

| Pod | Security context | Purpose |
|---|---|---|
| `hardened` | non-root, `drop: ALL`, `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem`, `seccompProfile: RuntimeDefault` | the unprivileged subject of the episode |
| `default` | image defaults (root, default capability set) | what "no securityContext" gives you |
| `unconfined` | seccomp `Unconfined` | contrast for the syscall phase |
| `privileged` + `hostPID` | `privileged: true` | **introspection-only** contrast: what disappears when protections are removed |

The privileged contrast pod is used strictly to **look** (list devices,
list processes, check masks), never to act on the host. `cleanup.sh` always
removes it. Optional on-camera bonus: label the namespace with Pod Security
Admission `restricted` and show the `privileged` pod being **rejected**, a
preview of the follow-up episode.

### Commands per phase (read-only inspection)

| Phase | Inside the pod | On the node / comparison |
|---|---|---|
| 1 | `uname -r` | `uname -r` on the node (same) |
| 3 | `cat /proc/self/status` | find the same process by PID from the node |
| 4 | `ls -l /proc/self/ns` | `lsns` / `ls -l /proc/<pid>/ns` (compare inode numbers) |
| 5 | `cat /sys/fs/cgroup/memory.max`, `free -m`, `nproc` | `cat /proc/meminfo` on the node (matches `free` inside) |
| 6 | `grep -E 'Cap(Eff\|Prm)\|NoNewPrivs' /proc/self/status` | `capsh --decode=<hex>` |
| 7 | `ls /dev`, `cat /proc/self/cgroup` | same `ls /dev` from the privileged pod |
| 8 | `grep Seccomp /proc/self/status` (`2` vs `0`) | `unconfined` pod for contrast |
| 9 | `grep -E 'kcore\|firmware\|timer_list' /proc/self/mountinfo` | `crictl inspect <id>` → `.info.runtimeSpec.linux.maskedPaths` |

### Observability tie-in

Consistent with the rest of the series, the episode's dashboard makes the
security story visible:

- **Kernel version per node:** `node_uname_info` (node-exporter). Kernel
  patch level is part of your security posture, and a mixed fleet is a
  finding.
- **Limit vs. view:** `container_spec_memory_limit_bytes` (what the cgroup
  enforces) next to host memory (what `free` inside still reports), the
  "limit is not isolation" point as two numbers.

---

## Artifacts (same package as other episodes)

```
episodes/security/01-security-is-linux-security/
├── README.md               # this design
├── narration.md            # 12 phases, ~35 min
├── storyboard.md           # history timeline, "one kernel" diagram, layer stack
├── lab-guide.md            # guided vs manual; per-phase commands + expected output
├── demo-flow-mapping.md
├── metadata.md             # SEO: "container escape", "namespaces", "seccomp"...
├── manifests/              # hardened / default / unconfined / privileged pods
├── promql/queries.md
├── dashboards/*.json
└── scripts/demo.sh, cleanup.sh
```

Make targets: `make demo-sec01` / `make cleanup-sec01`.

---

## Verify on the Lab Before Building

These are assumptions from the lab's known stack (K3s + containerd/runc,
Ubuntu 24.04, cgroup v2), **not yet confirmed on your nodes**:

1. **Unprivileged user namespaces on Ubuntu 24.04.** Ubuntu 24.04 restricts
   them via AppArmor (`kernel.apparmor_restrict_unprivileged_userns`), so an
   `unshare --user` contrast may behave differently than on a stock kernel.
   The `Seccomp:` mode field is the robust demo; a blocked-syscall contrast
   should be validated, with `mount` (needs `CAP_SYS_ADMIN`) as a fallback.
2. **Tooling in the image.** A stock `ubuntu:24.04` has `unshare`/`lsns`
   (util-linux) but not `ps` or `capsh`. Reading `/proc` directly suits the
   episode; decode capability hex on the node.
3. **`crictl inspect` output on K3s.** Ep 1 noted `runtimeSpec.cgroupsPath`
   was null there; confirm `.linux.maskedPaths` is populated.
4. **Pod Security Admission** is enabled and the namespace label behaves as
   expected (for the optional "rejected" bonus).
5. **User namespaces for pods (`hostUsers: false`)** depends on the lab's
   Kubernetes version; check before promising it in the hardening map.

---

## Where It Sits

The opener of a **Security Arc**, which builds on Season 1 (cgroups are the
Ep 1 foundation) and the observability dashboards. Candidate follow-ups
(ideas only, not committed):

| Candidate | Idea |
|---|---|
| 02 | What `securityContext` actually does: field → kernel feature, plus Pod Security Admission live |
| 03 | Anatomy of a container escape (defensive): runtime vs. config vs. kernel bugs, and why node patching matters |
| 04 | A second wall: gVisor / Kata via `RuntimeClass` |
| 05 | Detecting it: runtime detection signals from syscalls and audit |

---

*Designed 2026-11-30.*
