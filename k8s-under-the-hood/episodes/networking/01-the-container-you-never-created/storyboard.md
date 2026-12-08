# The Container You Never Created
## Full Visual Storyboard

> **Duration:** ~16 min · **Format:** a detective story about a hidden thing
> **Principle:** the same objects are shown through three lenses (kubectl,
> crictl, containerd) so the viewer sees what each one hides.

---

## Visual Style Guide

Same conventions as the series: dark terminal 18pt+, trimmed output, diagrams
white-on-dark, red for failure.

**Visual specs:** the exact elements, animation steps (keyed to spoken lines)
and AI/animator generation prompts for visuals V1-V9 are inline in
`narration.md` as `[VISUAL Vn]` blocks. This storyboard is the overview; the
narration is the build spec. Color legend: pause/sandbox orange, app
containers blue, namespaces green, failure red.

**Recurring visual:** the **three-lens stack**. A small panel in the corner
shows which layer we're looking through:

```
  kubectl   ──  sees: app containers only
  crictl    ──  sees: sandboxes + app containers
  containerd ──  sees: everything, including pause
```

The current lens is highlighted; pause only appears when the lens reaches
containerd.

---

## Key Visual Sequences

### Sequence A: One Container, Two Processes (hook, 0:00-1:00)

- `kubectl get pod hidden`: `1/1`, held on screen
- Cut to the node: `crictl pods`, with a red box around the extra row
- Title card: THE CONTAINER YOU NEVER CREATED

### Sequence B: The Count (1:00-3:30)

- Two numbers side by side: kubectl's Pod count vs crictl's sandbox count
- The three-lens stack builds; the `crictl ps` vs `containerd` reveal is the
  beat: the sandbox's container only shows up at the lowest lens

### Sequence C: The Event Stream (3:30-6:30) — the money shot

- Split screen: left pane streaming containerd events, right pane applying
  the Pod
- Freeze on the **first** create event; zoom on `image=...pause...`
- Overlay: `1st: pause` / `2nd: busybox` / `3rd: busybox`, appearing as
  the events scroll
- Final line on screen: "kubectl shows 2 containers. The node created 3."

### Sequence D: Anatomy (6:30-9:00)

- The process tree: shim at the top, three children, the pause row highlighted
- `STAT S` and `RSS` circled; `ls /proc/<pid>/root/`: almost empty, with the
  "no shell" caption
- Optional insert: the whole pause program on screen (it is a few lines)

### Sequence E: Shared Namespaces (9:00-11:30)

- The inode table: rows net/ipc/uts/pid/mnt; cells for pause and app side by
  side; matching inodes turn green, differing ones grey
- Diagram: a Pod as a box with a shared network/IPC/UTS layer and separate PID
  and mnt per container
- The `shared-pid` contrast: two `ps` outputs, `/pause` PID 1 highlighted

### Sequence F: Break It (11:30-14:00) — second money shot

- A three-row "before/after" table fills in as experiments run:

```
            sandbox     ip           netns         attempt  restarts
BEFORE      a1b2...     10.42.1.15   ...532xxx     0        0
AFTER-A     a1b2...     10.42.1.15   ...532xxx     0        1   <- app killed: IP kept
AFTER-B     f6e5...     10.42.1.16   ...533yyy     1        .   <- sandbox stopped: NEW IP
```

- Highlight the **unchanged** cells after A, the **changed** cells after B
- Full-frame text: THE POD IP BELONGS TO THE SANDBOX. Hold 3 seconds.

### Sequence G: Cost and Failure (14:00-15:30)

- The Pod's cgroup directory listing: two scopes, pause labelled
- Dashboard panel: pod-level vs container-level memory (the gap)
- A stuck `ContainerCreating` event line: `FailedCreatePodSandBox` highlighted,
  connected by an arrow to the pause container box

---

## Section-by-Section Storyboard

| Phase | Time | Visuals | Action |
|---|---|---|---|
| 1 Hook | 0:00-1:00 | Seq A | `1/1`, then the extra sandbox on the node |
| 2 Where is it | 1:00-3:30 | Seq B | counts, three-lens stack |
| 3 Catch it | 3:30-6:30 | Seq C | split-screen events, freeze on the pause image |
| 4 Anatomy | 6:30-9:00 | Seq D | process tree, tiny image, no shell |
| 5 Share | 9:00-11:30 | Seq E | inode table, localhost proof, shared-pid |
| 6 Break it | 11:30-14:00 | Seq F | before/after table, the IP lesson |
| 7 Cost + failure | 14:00-15:30 | Seq G | cgroup scopes, dashboard, FailedCreatePodSandBox |
| 8 Outro | 15:30-16:00 | Text | bridge to Part 02: who gives the namespace an IP? |

## Production Notes

- Record P3 (the event stream) as its own take. It's the signature shot and
  `catch-pause.sh` can be re-run as many times as needed.
- Prepare the before/after table in advance as a graphic; fill the cells from
  the real `snapshot` output so the numbers are the recording's own.
- The IP may not change after the sandbox is stopped if nothing else was
  allocated in between (host-local reuses the next free address). If so,
  lead with the **netns inode** and **attempt** changing, and call the IP
  "usually" in narration.
- Thumbnail concept: a Pod box with a faint second container inside it,
  "WHAT DID YOU NOT CREATE?" across the top.
