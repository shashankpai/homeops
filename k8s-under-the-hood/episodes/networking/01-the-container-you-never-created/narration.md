# The Container You Never Created
## Full Timestamped Narration

> **Format:** Verbatim spoken narration for 8 phases (~16 minutes).
> **Style:** A detective story about something the system hides from you.
> **Note:** command output shown below is illustrative until captured on the
> lab. Confirm real values (and fix any wording that depends on them) before
> recording; see the lab-guide's verify list.
>
> **How to record from this file:** every command block below is copied
> verbatim from the lab-guide section named in the phase header. Use the
> lab-guide's **Recording Run-Sheet** (top of `lab-guide.md`) for the terminal
> setup and pre-roll. **Terminal A** = workstation, **Terminal B** = SSH
> session on the worker. Variables: `SB` = the sandbox of `hidden`, `SB2` =
> the sandbox of `two-containers`. Each block is tagged `# A` or `# B`.
>
> **Visual cues:** inline `[VISUAL Vn — name]` blocks say what to show, when,
> and how it animates against the spoken lines. Each ends with a **Generation
> prompt** you can paste into an AI image/animation tool or hand to an
> animator. **CORE** visuals (V2, V3, V4, V6, V7) carry the episode; the rest
> are second tier.
>
> **Visual legend (probe style, same in every visual, every part):** built in
> the Remotion project `linux-content/video/ep03-remotion` (`src/nw01/`),
> canvas 1920x1080, background `#0B0D10`, hand-lettered headings and monospace
> terminal text. Colors (from the probe palette): **pause / sandbox = amber
> `#FFD166`** (dashed outline until it fills), your app containers = blue
> `#5794F2`, ready = green `#4ADE80`, failure = red `#FF5C6C`, neutral labels =
> grey `#9AA4B2`. Pause is ALWAYS amber, so viewers learn "amber = the hidden
> one" without being told. Any IPs, inode numbers or counters in a visual are
> placeholders: replace them with the real values from your recording.
>
> **Status:** V1 (Phase 1) is built to this legend. The colour hex values in
> the other V-block generation prompts still use the earlier dark palette and
> are superseded by this legend when those visuals are built.

---

## Phase 1 — Hook: One Container, Two Processes (0:00 – 1:00)
*(lab-guide Section 6 P2, first block, then the first `crictl pods` line)*

[0:00]

I'm going to run one container. Just one.

[0:05 — show terminal]

```bash
# A
apply_pod hidden-pod.yaml
kubectl wait --for=condition=Ready pod/hidden -n pause-lab --timeout=120s
kubectl get pod hidden -n pause-lab
```

```
NAME     READY   STATUS    RESTARTS   AGE
hidden   1/1     Running   0          12s
```

[0:20]

One out of one. One container. Kubernetes agrees: I asked for one, I got one. Now watch what the node thinks.

[0:30 — show terminal, on the node]

```bash
# B
sudo crictl pods --namespace pause-lab --name hidden
```

[0:40]

There's a second thing in here. Something I never asked for, never wrote in any YAML, never saw in any event. It was created before my container, it runs for as long as my Pod does, and every single Pod in your cluster has one. Today we find it.

> **[VISUAL V1 — Two views of one Pod]** · second tier · on screen 0:40–1:00 (~15 s)
> - **Elements:** two side-by-side cards. Left card titled `kubectl`: a Pod outline labelled `hidden` holding ONE blue box `app`, caption `READY 1/1`. Right card titled `the node`: the same Pod outline holding the blue `app` box plus a second, faint dashed box.
> - **Animation:**
>   1. on "There's a second thing in here" → the dashed box on the right fills orange, labelled `pause`, with a small tag "you never created this"
>   2. on "created before my container" → badge `1` on the orange box, badge `2` on the blue box
>   3. on "every single Pod in your cluster has one" → the right card duplicates into a grid of small Pods, each with an orange box
> - **Exit:** on "Today we find it." → cut to the title card.
> - **Generation prompt:** "Dark 1920x1080 flat technical diagram. Two cards side by side. Left card labelled 'kubectl' shows a Pod outline named 'hidden' with one blue (#4da3ff) rounded box labelled 'app' and the caption 'READY 1/1'. Right card labelled 'the node' shows the same Pod outline with the blue 'app' box and a second dashed-outline box that fills orange (#ff8c1a) and is labelled 'pause' with a small tag 'you never created this'. Monospace labels, minimal, no gradients. Animation: the dashed box fills in, number badges 1 and 2 pop onto the boxes, then the right card duplicates into a grid of small Pods each containing an orange box."

---

## Phase 2 — Where Is It? (1:00 – 3:30)
*(lab-guide Section 5 P1, then the rest of Section 6 P2)*

[1:00]

Let's start with a count. On this worker, how many Pods does Kubernetes say are running?

[1:10 — show terminal]

```bash
# A
kubectl get pods -A --field-selector spec.nodeName=$NODE --no-headers | wc -l
```

[1:20]

Now ask the container runtime how many *sandboxes* it's holding on the same node:

```bash
# B
sudo crictl pods -q | wc -l
```

[1:30]

Close to the same number, off by a few for terminated Pods that haven't been cleaned up — and that's the first clue. Every Pod has one of these sandboxes. Not just mine. kube-system, CoreDNS, node-exporter — every one. Even the Pods that use the host's network.

> **[VISUAL V0 — Pods vs sandboxes]** · second tier · on screen 1:10–1:35
> - **Elements:** two counters side by side. Left: `kubectl get pods` (grey) with a number. Right: `crictl pods -q` (amber outlines) with a number. A `≈` between them and a small grey note `terminated Pods not yet cleaned up`.
> - **Animation:**
>   1. on "how many Pods does Kubernetes say are running?" → the left counter ticks up to its value
>   2. on "how many *sandboxes* it's holding" → the right counter ticks up; the two numbers settle
>   3. on "every one. Even the Pods that use the host's network." → one amber dashed outline appears per Pod in a small grid, one for each sandbox
> - **Note:** the counts are placeholders until captured on the lab. The "off by a few" wording depends on the real values.
> - **Generation prompt:** "Dark 1920x1080 two-counter diagram. Left counter labelled 'kubectl get pods' in grey (#9AA4B2) showing a number. Right counter labelled 'crictl pods' with amber (#FFD166) outlined squares, one per sandbox, in a grid. A small '≈' between them and the grey note 'terminated Pods not yet cleaned up'. Monospace labels. Animation: left counter ticks up, right counter ticks up, outlines fill into the grid one by one."

[2:00]

So what is a sandbox? In Kubernetes' container runtime interface, a Pod isn't a container — it's a *sandbox*, an environment, and your containers live inside it. The kubelet's very first call for a new Pod is "run this sandbox." Only after that does it start your containers.

> **[VISUAL V2 — The 10-step map]** · CORE · on screen 2:00–2:25, then a thin strip at the top (returns at 15:40, see Phase 8)
> - **Elements:** a horizontal strip of 10 numbered steps: `1 API server stores Pod, scheduler picks node` · `2 kubelet notices (SyncPod)` · `3 kubelet asks the runtime: run sandbox` · `4 network namespace created` · `5 pause container starts` · `6 CNI ADD` · `7 veth + IP + routes` · `8 app containers start` · `9 routes + overlay` · `10 first packet`. Part labels underneath: steps 3–5 `Part 01`, 6–8 `Part 02`, 9–10 `Part 03`.
> - **Animation:**
>   1. all steps dim grey, then steps 3, 4, 5 light up (4 and 5 outlined orange)
>   2. on "The kubelet's very first call for a new Pod is 'run this sandbox.'" → step 3 pulses
>   3. on "Only after that does it start your containers." → a grey arrow runs from step 3 to step 8
> - **Exit:** shrinks to a thin strip at the top of the frame, steps 3–5 still lit.
> - **Note:** this map is a teaching simplification. The exact order of steps 5 and 6 (pause *started* vs CNI ADD) is on the verify list; don't add timing claims to the visual until confirmed on the lab.
> - **Generation prompt:** "Dark 1920x1080 horizontal process strip with 10 numbered steps as rounded rectangles with short mono labels: 1 API server stores Pod / scheduler picks node, 2 kubelet notices, 3 kubelet asks runtime to run sandbox, 4 network namespace created, 5 pause container starts, 6 CNI ADD, 7 veth + IP + routes, 8 app containers start, 9 routes + overlay, 10 first packet. All steps dim grey (#c9d1d9 at 30%) except steps 3, 4, 5 highlighted, with 4 and 5 outlined orange (#ff8c1a). Under the strip, bracket labels: 'Part 01' under 3-5, 'Part 02' under 6-8, 'Part 03' under 9-10. Animation: steps light up in order, step 3 pulses, a thin arrow draws from step 3 to step 8."

> **[VISUAL V3 — Three-lens stack]** · CORE · on screen 2:25–3:30 (full-frame to 2:30, then corner mini-map while the terminal runs)
> - **Elements:** three horizontal layers stacked top to bottom, each with an eye icon: `kubectl` (Kubernetes API), `crictl` (container runtime interface), `containerd` (the runtime itself). Beside each layer, the boxes it can see.
> - **What each layer sees:** `kubectl` → one blue box `app`. `crictl pods` → the sandbox as an orange *dashed outline*. `crictl ps` → only the blue `app`. `containerd` → a solid orange `pause` box AND the blue `app`.
> - **Animation:**
>   1. on "Look at the two listings side by side." → the `crictl` layer lights up; `crictl pods` shows the orange dashed sandbox outline, `crictl ps` shows only blue
>   2. on "Only my app container. The sandbox's own container isn't listed here." → a small ✕ over the pause box in the `crictl ps` row
>   3. on "ask containerd directly — the layer underneath" → the view drops to the bottom layer
>   4. on "There it is. A real container." → the orange `pause` box fills solid; on "it's called pause" → image label `pause` appears on it
> - **Exit / reuse:** shrinks to a corner mini-map. Highlight the current lens as the terminal runs: `crictl pods` / `crictl ps` light the middle layer, `k3s ctr` lights the bottom layer.
> - **Generation prompt:** "Dark 1920x1080 diagram of three stacked horizontal layers, each with an eye icon, labelled top to bottom 'kubectl (Kubernetes API)', 'crictl (CRI)', 'containerd (runtime)'. To the right of each layer, the objects that layer can see: kubectl sees one blue (#4da3ff) box 'app'; crictl sees an orange (#ff8c1a) dashed-outline box labelled 'sandbox' plus the blue app box (with the orange box crossed out in the 'crictl ps' row); containerd sees a solid orange box 'pause' and the blue 'app'. Monospace labels. Animation: highlight moves down layer by layer; the dashed orange outline becomes a solid filled box when it reaches the containerd layer."

[2:30 — show terminal]

Look at the two listings side by side. `crictl pods` — the sandbox. `crictl ps` for that sandbox:

```bash
# B
SB=$(sudo crictl pods --namespace pause-lab --name hidden --state ready -q | head -1)
sudo crictl ps --pod $SB
```

[2:45]

Only my app container. The sandbox's own container isn't listed here. To find it, I have to ask containerd directly — the layer underneath:

```bash
# B
sudo k3s ctr -n k8s.io containers ls | grep -E "^CONTAINER|${SB:0:12}"
```

[3:05]

There it is. A real container. The same ID as the sandbox. And look at the image: it's called pause. Remember that name.

---

## Phase 3 — Catch It Being Born (3:30 – 6:30)
*(lab-guide Section 7 P3, two panes; re-take with `scripts/catch-pause.sh`)*

[3:30]

Seeing it exist is one thing. I want to see it get *created*. Because here's the strange part: when a Pod starts, Kubernetes tells you about the image pull, the container creation, the start. It never mentions this one.

[3:50]

So let's listen at the layer that does the work. I'll stream containerd's events on the node, in one pane, and create a Pod in another.

> **[VISUAL V4 — Creation timeline]** · CORE · on screen 3:50–4:00 full-frame, then corner mini-map through 5:40
> - **Elements:** a left-to-right sequence with two lanes, `kubelet` (grey) and `containerd` (the runtime). Three numbered create markers on the containerd lane: `#1 pause` (orange), `#2 server` (blue), `#3 sidecar` (blue). Arrows from the kubelet lane: `run sandbox` → #1, `create container: server` → #2, `create container: sidecar` → #3. Between #1 and #2, a small grey dashed note `network set up (CNI: Part 02)`.
> - **Animation:**
>   1. on "listen at the layer that does the work" → the two lanes draw in
>   2. at 4:00 (split terminal appears) → the timeline shrinks to a corner
>   3. on "Create events arriving... three of them." → markers #1, #2, #3 pop in, one per event line as it appears on screen (sync in the edit)
>   4. on "The pause image. *Before* anything of mine." (4:35) → #1 flashes orange and a line connects it to the first event line in the terminal
>   5. on "every time you create a Pod, the runtime creates a container you didn't ask for, *first*" (4:55) → full-frame text over the timeline, `1st: a container you didn't ask for`
> - **Note:** show only what the event capture proves (the create order). The position of the CNI note relative to the pause *start* is on the verify list; if the lab shows a different order, move or drop the grey note.
> - **Generation prompt:** "Dark 1920x1080 sequence diagram with two horizontal lanes: 'kubelet' in light grey (#c9d1d9) on top and 'containerd' below. Arrows from kubelet to containerd labelled 'run sandbox', 'create container: server', 'create container: sidecar'. On the containerd lane, three numbered rounded markers in order: '#1 pause' orange (#ff8c1a), '#2 server' blue (#4da3ff), '#3 sidecar' blue. A small dashed grey note between #1 and #2: 'network set up (CNI: Part 02)'. Monospace labels. Animation: lanes draw in, arrows animate left to right, markers pop in one by one, marker #1 glows orange at the end."

[4:00 — show split terminal]

```bash
# B, pane 1: stream creation events live (Ctrl-C when done)
sudo k3s ctr events | grep --line-buffered "/containers/create" | cut -c1-260
```

```bash
# A, pane 2: create the Pod
kubectl delete pod two-containers -n pause-lab --ignore-not-found
apply_pod two-containers.yaml
kubectl wait --for=condition=Ready pod/two-containers -n pause-lab --timeout=120s
```

[4:20]

Watch pane one. Create events arriving... three of them. Read the image on the first one.

[4:35 — highlight the first create event]

The pause image. *Before* anything of mine. Then the next two: busybox, busybox — my server container and my sidecar.

[4:55]

Let me say that again, because it's the whole episode in one sentence: every time you create a Pod, the runtime creates a container you didn't ask for, *first*, and then yours.

[5:15 — show kubectl output]

And `kubectl`'s view of that same Pod: two containers. Server and sidecar. If you only ever look through kubectl, this hidden container does not exist.

```bash
# A
kubectl get pod two-containers -n pause-lab -o jsonpath='{range .spec.containers[*]}{.name}{"\t"}{.image}{"\n"}{end}'
```

[5:40]

So why does it come first? What's it for? To answer that, we need to take it apart.

---

## Phase 4 — Anatomy (6:30 – 9:00)
*(lab-guide Section 8 P4)*

[6:30]

Before we look at the process, here's the picture in plain terms. Think of a shared apartment. The lease is in one person's name, and that lease holds the address, the utilities, and the front door key. The roommates come and go: one moves out, another moves in, but the address on the mail never changes. The pause container is the lease. It doesn't cook, it doesn't study, it doesn't do any of the work of the house. It just stays on the lease, so the address and the utilities survive every roommate.

> **[VISUAL V5a — The lease metaphor]** · second tier · on screen 6:30–6:50, then fades before the terminal
> - **Elements:** an apartment outline labelled `Pod`, with an orange `lease: pause` tag on the door holding three labels, `address (IP)`, `utilities (network)`, `key (hostname)`. Two blue roommate figures labelled `server` and `sidecar`, each with a small grey `comes and goes` tag.
> - **Animation:**
>   1. on "Think of a shared apartment" → the apartment outline draws
>   2. on "The lease is in one person's name" → the orange lease tag appears on the door, the three labels attach to it
>   3. on "The roommates come and go" → the two blue figures walk in and out, the orange lease tag stays put
>   4. on "It just stays on the lease" → the orange tag pulses, the address label stays lit while the roommates fade
> - **Generation prompt:** "Dark 1920x1080 flat illustration of a shared apartment outline labelled 'Pod'. A large amber (#FFD166) lease tag on the front door labelled 'pause' with three attached labels: 'address (IP)', 'utilities (network)', 'key (hostname)'. Two blue (#5794F2) figures labelled 'server' and 'sidecar' walk in and out of the apartment with grey 'comes and goes' tags. Monospace labels, minimal. Animation: the apartment draws, the lease tag attaches to the door, roommates enter and leave while the lease tag stays fixed."

First, the process view. On the node, here's the pause container's process, and who its parent is.

> **[VISUAL V5 — Process tree and the pause image]** · second tier · on screen 6:30–6:55, returns 7:30–8:30
> - **Elements:** a process tree. Top: `containerd-shim` (grey, one per Pod). Three children: `pause` (orange, tagged `STAT S`, a tiny memory bar), `server` (blue, larger memory bar), `sidecar` (blue, larger memory bar). A second panel (7:30) zooms into the pause box: the image root containing a single file `/pause` and nothing else.
> - **Animation:**
>   1. on "One shim process per Pod" → the shim box appears
>   2. on "the pause process, my server, my sidecar. All siblings." → the three children drop in one by one
>   3. on "state S — sleeping" → a small `Zzz` and `S` tag on pause; on "a few hundred kilobytes" → its memory bar draws far shorter than the others
>   4. at 7:30 "No shell. No tools." → zoom into pause: an almost-empty filesystem listing with one file, `/pause`
>   5. at 8:00 "it calls the pause system call" → a looping arrow labelled `pause() — sleep until a signal`
> - **Generation prompt:** "Dark 1920x1080 process-tree diagram. Top box 'containerd-shim' (light grey). Three child boxes below: 'pause' orange (#ff8c1a) with a tag 'STAT S', a 'Zzz' glyph and a very short memory bar; 'server' and 'sidecar' blue (#4da3ff) with longer memory bars. A second panel zooms into the pause box showing a filesystem tree with one file '/pause' and nothing else, with the caption 'no shell, no tools'. A small loop arrow labelled 'pause(): sleep until a signal'. Monospace labels, minimal."

[6:40 — show terminal]

```bash
# B
SB2=$(sudo crictl pods --namespace pause-lab --name two-containers --state ready -q | head -1)
PAUSE_PID=$(sudo crictl inspectp $SB2 | jq -r .info.pid)
SHIM=$(ps -o ppid= -p $PAUSE_PID | tr -d ' ')

ps -o pid,ppid,stat,rss,args -p $PAUSE_PID
ps -o pid,ppid,stat,rss,args --ppid $SHIM
```

[6:55]

One shim process per Pod, and under it: the pause process, my server, my sidecar. All siblings. Look at pause: state S — sleeping. Resident memory: a few hundred kilobytes. It's not doing anything.

[7:25]

And that's the point. Let's look inside.

[7:30 — show terminal]

```bash
# B
sudo ls /proc/$PAUSE_PID/root/
sudo crictl images | grep -i -E "^IMAGE|pause"
```

[7:40]

No shell. No tools. A single tiny binary called pause. You can't exec into it; there's nothing to run. The image itself is a few hundred kilobytes.

[8:00]

Its code is about as short as a program can be: it sets up a few signal handlers, and then it calls the pause system call — which means "sleep until a signal arrives." That's all it ever does. It's a placeholder with a job: stay alive.

> **[VISUAL V5b — What pause is for]** · supports the anatomy narration · on screen 8:00–8:25
> - **Elements:** three short statements stacked: `holds the sandbox's network, IPC and hostname namespaces`, `app containers join those namespaces`, `as PID 1 (opt-in), reaps zombie processes`. A line above them: `a tiny placeholder process`.
> - **Animation:** statements appear one by one as the narration reaches "holds the namespaces", "join", and "PID 1" respectively.
> - **Generation prompt:** "Dark 1920x1080 slide. Title 'What the pause container is for'. A large amber (#FFD166) box 'pause' with the caption 'a tiny placeholder process'. Three statements appear in sequence to its right: 'holds the sandbox's network, IPC and hostname namespaces', 'app containers join those namespaces', 'as PID 1 (opt-in), reaps zombie processes'. Monospace labels, minimal."

[8:30]

Why does staying alive matter? Because of what it's *holding*.

---

## Phase 5 — Shared Namespaces (9:00 – 11:30)
*(lab-guide Section 9 P5)*

[9:00]

A container is a process wearing namespaces. In a Pod, several containers need to wear *the same* network. They need to talk over localhost. They need to share one IP. So what holds that network namespace, so that it outlives any single container?

[9:25]

The sandbox. The runtime creates the network namespace for the sandbox, and the pause container is the process that lives inside it for as long as the Pod does. The IPC and hostname namespaces, the pause container creates itself. And every other container in the Pod *joins* them. Let me prove it: first by reading what the runtime told the pause container to do, then with inode numbers.

> **[VISUAL V6 — The shared room]** · CORE · on screen 9:25–10:30; elements return at 10:25 (localhost) and 11:00–11:20 (shared PID)
> - **Elements:** a large Pod outline. Inside it, a wide green band across the top labelled `shared by every container in the Pod: network · IPC · hostname`. Orange `pause` box anchored inside the band. Two blue boxes, `server` and `sidecar`, below it, each with its own small grey chips `PID` and `mnt (filesystem)` that do NOT merge into the band.
> - **Animation:**
>   1. on "The sandbox." → the empty Pod outline draws
>   2. on "The runtime creates the network namespace for the sandbox" → the green band appears with the sub-label `network namespace: created by the runtime`
>   3. on "the pause container is the process that lives inside it" → the orange `pause` box drops into the band
>   4. on "The IPC and hostname namespaces, the pause container creates itself" → two green chips `IPC` `UTS`, labelled `created by pause`, appear on the band
>   5. on "every other container in the Pod joins them" → `server` and `sidecar` slide in; dotted arrows run from each up to the band
>   6. at 10:00 "Network: same number as pause. IPC: same. UTS: same. But pid and mnt: different." → an inode table (rows `net ipc uts pid mnt`, columns pause / server / sidecar) fills in row by row; matching inodes turn green, differing ones grey. Use the real inode numbers from the recording.
>   7. at 10:45 "The sidecar reached the server over localhost" → a two-way arrow between `server` and `sidecar` inside the Pod, labelled `127.0.0.1:8080`
>   8. at 11:20 "slash pause, PID 1" → a dashed ring labelled `shareProcessNamespace: true` encircles everything; a `PID 1` badge lands on the orange box
> - **Note:** who creates which namespace is shown on `crictl inspectp` below. If the lab output differs from this description, fix the sub-labels in steps 2 and 4 before rendering.
> - **Generation prompt:** "Dark 1920x1080 diagram of one Pod as a large rounded outline. A wide green (#3fb950) band across the top labelled 'shared by every container: network, IPC, hostname'. An orange (#ff8c1a) box 'pause' inside the band, with small green chips 'IPC' and 'UTS' marked 'created by pause' and a label 'network namespace: created by the runtime'. Below, two blue (#4da3ff) boxes 'server' and 'sidecar', each with small grey chips 'PID' and 'mnt' that stay separate from the band. Dotted arrows from both blue boxes up into the band. Later states: an inode comparison table overlay (rows net, ipc, uts, pid, mnt) with matching cells green and differing cells grey; a two-way arrow between server and sidecar labelled '127.0.0.1:8080'; a dashed ring labelled 'shareProcessNamespace: true' around all boxes with a 'PID 1' badge on the orange box. Monospace labels, minimal."

```bash
# B  (what the runtime told the pause container to do; confirm on the lab)
sudo crictl inspectp $SB2 | jq '.info.runtimeSpec.linux.namespaces'
```

[9:40 — show terminal]

```bash
# B  (SB2 and PAUSE_PID are still set from Phase 4)
PAUSE_PID=$(sudo crictl inspectp $SB2 | jq -r .info.pid)
for c in $(sudo crictl ps --pod $SB2 -q); do
  PID=$(sudo crictl inspect $c | jq -r .info.pid)
  NAME=$(sudo crictl inspect $c | jq -r .status.metadata.name)
  echo "== $NAME (pid $PID) vs pause (pid $PAUSE_PID)"
  for ns in net ipc uts pid mnt; do
    printf "  %-4s pause=%-22s app=%s\n" $ns "$(sudo readlink /proc/$PAUSE_PID/ns/$ns)" "$(sudo readlink /proc/$PID/ns/$ns)"
  done
done
```

[10:00]

Network: same number as pause. IPC: same. UTS: same. But pid and mnt: different — each container keeps its own processes and filesystem. So the Pod is: shared network, shared hostname, shared IPC — separate everything else.

[10:25 — show terminal]

And the practical proof — two containers, one Pod. The server listens on 127.0.0.1. The sidecar is a *different container*. Watch its logs:

```bash
# A
kubectl logs two-containers -n pause-lab -c sidecar --tail=3
```

```
hello from the server container
```

[10:45]

The sidecar reached the server over localhost. Two containers, one loopback, because both sit inside the namespace the pause container owns.

[11:00]

One more namespace is *not* shared by default: PIDs. From inside my container, I can't see pause. But there's a setting:

[11:10 — show terminal]

```bash
# A
kubectl exec hidden -n pause-lab -- ps

apply_pod shared-pid.yaml
kubectl wait --for=condition=Ready pod/shared-pid -n pause-lab --timeout=120s
kubectl exec shared-pid -n pause-lab -- ps
```

[11:20]

Flip shareProcessNamespace to true — and there it is: slash pause, PID 1, in my own Pod. That's its second job: as PID 1, it reaps zombie processes, so orphans don't pile up.

---

## Phase 6 — Break It (11:30 – 14:00)
*(lab-guide Section 10 P6; `snapshot.sh` prints each line)*

[11:30]

Now the experiment that makes it click: let's kill things, and watch what happens to the IP.

> **[VISUAL V7 — Who owns the IP]** · CORE · on screen 11:30–14:00 (corner mini-map while commands run; full-frame for each result)
> - **Elements:** a Pod with an orange-outlined sandbox box. Inside: a green `network namespace` chip carrying the IP label (placeholder `10.42.1.15`), the orange `pause` box, and the blue `app` box. Beneath it, a three-row table with columns `sandbox · IP · netns · attempt · restarts` for `BEFORE`, `AFTER-A`, `AFTER-B`. Use the real values from `snapshot.sh`.
> - **Animation:**
>   1. 11:40 baseline → the table's `BEFORE` row fills
>   2. 12:00 "kill my application container" → the blue `app` box flashes, vanishes, and a new blue box fades in; `restarts` ticks +1. The sandbox, the namespace chip and the IP label stay put, each stamped `unchanged`. `AFTER-A` row fills, unchanged cells shaded green
>   3. 12:35 "the network never noticed" → a caption under the Pod: `the sandbox was still there`
>   4. 12:55 "stop the sandbox" → the whole orange sandbox outline dissolves; the IP label fades with it
>   5. 13:20 "it builds a new one" → a new sandbox outline builds with a new IP label (placeholder `10.42.1.16`); `attempt` ticks +1. `AFTER-B` row fills, changed cells highlighted
>   6. 13:50 → full-frame text, hold 3 s: `THE POD IP BELONGS TO THE SANDBOX`
> - **Note:** the IP may not change if nothing else was allocated in between (host-local reuses the next free address). If so, highlight the changed **sandbox id** and **attempt** cells, drop the IP and netns highlights (the netns inode was unchanged on the lab), and keep the caption but say "usually a new IP" in the voice-over.
> - **Generation prompt:** "Dark 1920x1080 before/after diagram. A Pod outline containing an orange (#ff8c1a) outlined 'sandbox' box. Inside it: a green (#3fb950) chip 'network namespace' carrying an IP label '10.42.1.15', an orange 'pause' box and a blue (#4da3ff) 'app' box. Below, a table with columns sandbox, IP, netns, attempt, restarts and rows BEFORE, AFTER-A, AFTER-B. Animation sequence: (A) the blue app box flashes, disappears and is replaced by a new blue box while the sandbox, namespace chip and IP stay and are stamped 'unchanged'; (B) the whole orange sandbox outline dissolves including its IP label, then a new orange sandbox builds with IP '10.42.1.16'. Final frame: large text 'THE POD IP BELONGS TO THE SANDBOX'. Monospace labels, minimal."

[11:40 — show terminal]

First, a baseline for my Pod. IP address, the network namespace inode, and the sandbox's attempt counter.

```bash
# B
SB=$(sudo crictl pods --namespace pause-lab --name hidden --state ready -q | head -1)
sudo crictl inspectp $SB | jq -r .status.metadata.namespace      # safety check: must print pause-lab
```

```bash
# A
bash episodes/networking/01-the-container-you-never-created/scripts/snapshot.sh BEFORE
```

```
BEFORE     sandbox=a1b2c3d4e5f6  ip=10.42.1.15  restarts=0  netns=net:[4026532xxx] attempt=0
```

[12:00]

Experiment one: kill my application container.

```bash
# B
sudo crictl stop $(sudo crictl ps --pod $SB -q | head -1)
```

[12:15]

The kubelet notices and restarts it. Restart count: one. And now the snapshot:

```bash
# A
bash episodes/networking/01-the-container-you-never-created/scripts/snapshot.sh AFTER-A
```

```
AFTER-A    sandbox=a1b2c3d4e5f6  ip=10.42.1.15  restarts=1  netns=net:[4026532xxx] attempt=0
```

[12:35]

Same sandbox. Same IP. Same network namespace. My application died and came back, and the network never noticed — because the sandbox, with its pause container, was still there the whole time.

[12:55]

Experiment two: stop the *sandbox*. The pause container goes with it.

[13:05 — show terminal]

```bash
# B
sudo crictl stopp $SB
```

[13:20]

Watch the kubelet: it notices the sandbox is gone, and it builds a new one. New pause container. A new sandbox id. And:

```bash
# A  (give it ~30-60 s for the new sandbox to become ready)
bash episodes/networking/01-the-container-you-never-created/scripts/snapshot.sh AFTER-B
```

```
AFTER-B    sandbox=f6e5d4c3b2a1  ip=10.42.1.16  restarts=...  netns=net:[4026532xxx] attempt=1
```

[13:40]

New sandbox. A new IP. Same Pod name. Same image. Different address.

[13:50]

That's the sentence I want you to leave with: **the Pod's IP belongs to the sandbox, not to your application.** Applications come and go; the IP lives and dies with the sandbox.

---

## Phase 7 — Hidden Cost and Failure Mode (14:00 – 15:30)
*(lab-guide Section 11 P7)*

[14:00]

Quick note on the cost. That pause container is a real process in a real cgroup. If we list the Pod's cgroup directory — the same pod-level path we read in Season 1 — there's a scope for pause next to the scope for my app.

> **[VISUAL V8 — The cgroup tree]** · second tier · on screen 14:00–14:50
> - **Elements:** a tree: `kubepods.slice` → `kubepods-burstable.slice` → `kubepods-burstable-pod<uid>.slice` (carrying `memory.current`) → two leaves: `cri-containerd-<id>.scope` orange (pause) and `cri-containerd-<id>.scope` blue (app). A stacked bar to the side: pod total = blue app slice + a thin orange sliver.
> - **Animation:**
>   1. on "list the Pod's cgroup directory" → the tree draws top-down, with a small `Season 1` badge on the path
>   2. on "a scope for pause next to the scope for my app" → the two leaves appear, orange then blue
>   3. on "Tiny, but one per Pod." → the pod subtree replicates into a row of small copies, each with an orange leaf
>   4. on "the difference between pod-level memory and the sum of your containers" → the stacked bar fills: blue app slice, then the thin orange sliver labelled `pause overhead`
> - **Generation prompt:** "Dark 1920x1080 cgroup tree diagram: 'kubepods.slice' > 'kubepods-burstable.slice' > 'kubepods-burstable-pod<uid>.slice' (labelled with memory.current), splitting into two leaf nodes 'cri-containerd-<id>.scope', one orange (#ff8c1a) labelled pause and one blue (#4da3ff) labelled app. A small 'Season 1' callback badge. Next to it a stacked horizontal bar: a long blue 'app containers' segment and a thin orange 'pause overhead' sliver, summing to 'pod-level memory'. Animation: tree draws top-down, leaves appear, the subtree duplicates into many small copies, the bar fills."

[14:20 — show terminal]

```bash
# A
POD_UID=$(kubectl get pod hidden -n pause-lab -o jsonpath='{.metadata.uid}')
echo $POD_UID
```

```bash
# B  (paste the POD_UID printed in A; hidden has requests, so it is Burstable)
POD_UID=<paste here>
UID_US=${POD_UID//-/_}
CG=/sys/fs/cgroup/kubepods.slice/kubepods-burstable.slice/kubepods-burstable-pod${UID_US}.slice
sudo ls -d $CG/cri-containerd-*.scope
sudo cat $CG/memory.current
```

[14:30]

Tiny, but one per Pod. Across a busy node that's a lot of extra processes, and in metrics it shows up as the difference between pod-level memory and the sum of your containers. That's what this dashboard panel is showing.

[14:50]

And the failure mode: that pause image has to come from somewhere. If your node can't pull it — a locked-down network, a private registry, a typo in the sandbox image setting — then *every new Pod* on that node gets stuck in ContainerCreating, with an event called FailedCreatePodSandBox. Now you know exactly what that event is talking about: the sandbox's hidden container couldn't start.

[15:00]

So where does that image come from? By default, containerd pulls the sandbox image from its registry the first time a node needs it, then keeps it cached for every Pod after. On a restricted network, you have three ways to supply it: point the registry at an internal mirror, import the image tarball onto each node yourself, or point the sandbox image setting at an image in your own registry. Check your K3s version's docs for the exact keys before you rely on them.

> **[VISUAL V9b — Where the pause image comes from]** · second tier · on screen 15:00–15:25 (slides "Where the pause image comes from" and "No registry access?")
> - **Elements:** a chain `kubelet: run sandbox` → `containerd: sandbox image setting` → `docker.io/rancher/mirrored-pause:3.10.2` (amber). Below it, three green options: `1. Mirror registry`, `2. Preload the tarball`, `3. Point sandbox at your image`.
> - **Animation:** the chain links left to right; the amber image box glows; the three green options fade in one at a time on "a mirror", "tarball", "your own registry".
> - **Note:** the image reference is the one captured on the lab. The setting names and file paths are unverified for this K3s version; keep the caption until they are confirmed.
> - **Generation prompt:** "Dark 1920x1080 diagram. Left-to-right chain of boxes: 'kubelet: run sandbox' (grey), 'containerd: sandbox image setting' (grey), 'docker.io/rancher/mirrored-pause:3.10.2' (amber #FFD166). Below, three green (#4ADE80) option chips appear one by one: '1. Mirror registry', '2. Preload the tarball', '3. Point sandbox at your image'. Monospace labels, minimal."

> **[VISUAL V9 — The failure chain]** · second tier · on screen 14:50–15:25
> - **Elements:** a left-to-right chain: `Pod created` → `kubelet: run sandbox` → `pull the sandbox (pause) image` → red ✕ `pull fails` → `Pod stuck: ContainerCreating` with the event name `FailedCreatePodSandBox`. Greyed-out box at the end: `your app image: never pulled`.
> - **Animation:**
>   1. on "that pause image has to come from somewhere" → the first three boxes link left to right; the third box is orange
>   2. on "If your node can't pull it" → the red ✕ lands on step three
>   3. on "every new Pod on that node gets stuck in ContainerCreating" → a stack of small Pod cards piles up under `ContainerCreating`
>   4. on "FailedCreatePodSandBox" → the event name appears in red; the greyed app-image box fades in last
> - **Generation prompt:** "Dark 1920x1080 left-to-right failure chain of five rounded boxes: 'Pod created' (grey #c9d1d9), 'kubelet: run sandbox' (grey), 'pull sandbox image (pause)' (orange #ff8c1a), 'pull fails' (red #f85149 with a cross), 'Pod stuck: ContainerCreating' (red) annotated with the event name 'FailedCreatePodSandBox'. A greyed-out box 'your app image: never pulled' at the end. A stack of small Pod cards piling up under the final box. Monospace labels. Animation: boxes link left to right, the cross lands on the third, the card stack grows, event name appears."

---

## Phase 8 — Outro (15:30 – 16:00)

[15:30]

So: every Pod is a sandbox, anchored by a container you never created, and your containers join the namespaces that sandbox holds.

[15:40]

But there's something we skipped. Right after that namespace is created, it's nearly empty: just a loopback that isn't even up. No eth0. No IP. So who gives it one? Not Kubernetes — that job belongs to the CNI plugin. In the next part, we run one by hand and watch it build a Pod's network from nothing.

> **[VISUAL V2 (reuse) — The 10-step map, steps 6–8 highlighted]** · CORE · on screen 15:40–16:00
> - **Animation:** the strip returns full-frame; steps 3–5 dim to a "done" tint; steps 6–7 light up with a large `?` over step 6 and the caption `who gives this namespace an IP?`; the `Part 02` bracket pulses. At 15:55 → end card: `Part 02: A Pod Gets Its Network`.
> - **Generation prompt:** same as V2, with steps 3–5 in a muted 'done' tint, steps 6–7 highlighted with a large '?' above step 6 and the caption 'who gives this namespace an IP?', then a closing end card reading 'Part 02: A Pod Gets Its Network'.

[15:55]

Go run `crictl pods` on one of your nodes. Count the sandboxes. See you in Part 02.
