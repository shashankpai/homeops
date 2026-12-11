# The Container You Never Created: Slide Narration

> Record these slides first, without the terminal demo. Each slide lists the
> spoken lines and the matching timestamp in `../narration.md`. Demo sections
> (`[show terminal]`) are recorded later from the main narration.
>
> Slide order matches `pause-container-slides.html`.

---

## Slide 1: The Container You Never Created (title)

*Main narration 0:00*

I'm going to run one container. Just one.

---

## Slide 2: Two views of one Pod

*Main narration 0:40*

Kubernetes shows one container for this Pod. There's a second thing in here. Something I never asked for, never wrote in any YAML, never saw in any event. It was created before my container, it runs for as long as my Pod does, and every single Pod in your cluster has one. Today we find it.

---

## Slide 3: Pods vs sandboxes on one node

*Main narration 1:00 to 1:30*

Let's start with a count. On this worker, how many Pods does Kubernetes say are running? Now ask the container runtime how many sandboxes it's holding on the same node. Close to the same number, off by a few for terminated Pods that haven't been cleaned up. That's the first clue. Every Pod has one of these sandboxes. Not just mine. kube-system, CoreDNS, node-exporter, every one. Even the Pods that use the host's network.

---

## Slide 4: From Pod to first packet (10-step map)

*Main narration 2:00*

So what is a sandbox? In Kubernetes' container runtime interface, a Pod isn't a container. It's a sandbox, an environment, and your containers live inside it. The kubelet's very first call for a new Pod is "run this sandbox." Only after that does it start your containers.

---

## Slide 5: Three lenses (kubectl, crictl, containerd)

*Main narration 2:25 to 3:05*

Three layers can see this Pod, and each one shows you something different. kubectl shows the Pod's app container. crictl shows the sandbox as a separate thing. Ask containerd directly, the layer underneath, and there it is: a real container, with the same ID as the sandbox. Its image is called pause. Remember that name.

---

## Slide 6: Creation order (#1 pause, #2 server, #3 sidecar)

*Main narration 3:30 to 5:40*

Seeing it exist is one thing. I want to see it get created. When a Pod starts, Kubernetes tells you about the image pull, the container creation, the start. It never mentions this one. Listen at the layer that does the work, and you'll see three create events, in order. The first one is the pause image, before anything of mine. Then the next two: my server container and my sidecar.

Every time you create a Pod, the runtime creates a container you didn't ask for, first, and then yours.

---

## Slide 7: Think of it as the lease

*Main narration 6:30 (new block V5a)*

Think of a shared apartment. The lease is in one person's name, and that lease holds the address, the utilities, and the front door key. The roommates come and go: one moves out, another moves in, but the address on the mail never changes. The pause container is the lease. It doesn't cook, it doesn't study, it doesn't do any of the work of the house. It just stays on the lease, so the address and the utilities survive every roommate.

---

## Slide 8: One shim per Pod, three siblings under it

*Main narration 6:55 and 7:25*

One shim process per Pod, and under it: the pause process, my server, my sidecar. All siblings. Look at pause: state S, sleeping. Its resident memory is a few hundred kilobytes. It's not doing anything.

And that's the point. Let's look inside.

---

## Slide 9: Inside the pause image

*Main narration 7:40 to 8:00*

No shell. No tools. A single tiny binary called pause. You can't exec into it; there's nothing to run. The image itself is a few hundred kilobytes.

---

## Slide 10: What the pause container is for

*Main narration 8:00 to 8:30*

Its code is about as short as a program can be. It sets up a few signal handlers, and then it calls the pause system call, which means "sleep until a signal arrives." That's all it ever does. It's a placeholder with a job: stay alive.

Why does staying alive matter? Because of what it's holding.

---

## Slide 11: The pause container holds the room

*Main narration 9:00 to 9:25*

A container is a process wearing namespaces. In a Pod, several containers need to wear the same network. They need to talk over localhost. They need to share one IP. So what holds that network namespace, so that it outlives any single container?

The sandbox. The runtime creates the network namespace for the sandbox, and the pause container is the process that lives inside it for as long as the Pod does. The IPC and hostname namespaces, the pause container creates itself. And every other container in the Pod joins them.

---

## Slide 12: Which namespaces match the pause container?

*Main narration 10:00*

Network: same as pause. IPC: same. UTS: same. But pid and mnt: different. Each container keeps its own processes and filesystem. So the Pod is: shared network, shared hostname, shared IPC, and separate everything else.

---

## Slide 13: Opt-in: share the PID namespace

*Main narration 11:00 to 11:20*

One more namespace is not shared by default: PIDs. From inside my container, I can't see pause. But there's a setting called shareProcessNamespace. Flip it to true, and pause shows up as PID 1 in my own Pod. That's its second job: as PID 1, it reaps zombie processes, so orphans don't pile up.

---

## Slide 14: Kill the app, then kill the sandbox

*Main narration 11:30 to 13:20*

Now the experiment that makes it click: let's kill things, and watch what happens to the IP.

Experiment one: kill my application container. The kubelet notices and restarts it. Same sandbox. Same IP. Same network namespace. My application died and came back, and the network never noticed, because the sandbox, with its pause container, was still there the whole time.

Experiment two: stop the sandbox. The pause container goes with it. The kubelet notices the sandbox is gone, and it builds a new one. New pause container. A new sandbox ID, and a new IP.

---

## Slide 15: The Pod's IP belongs to the sandbox

*Main narration 13:50*

That's the sentence I want you to leave with: the Pod's IP belongs to the sandbox, not to your application. Applications come and go. The IP lives and dies with the sandbox.

---

## Slide 16: Pause has a real cgroup scope

*Main narration 14:00 to 14:30*

Quick note on the cost. That pause container is a real process in a real cgroup. There's a scope for pause next to the scope for my app. Tiny, but one per Pod. Across a busy node that's a lot of extra processes, and in metrics it shows up as the difference between pod-level memory and the sum of your containers.

---

## Slide 17: No pause image, no Pod

*Main narration 14:50*

The failure mode: that pause image has to come from somewhere. If your node can't pull it, then every new Pod on that node gets stuck in ContainerCreating, with an event called FailedCreatePodSandBox. Now you know exactly what that event is talking about: the sandbox's hidden container couldn't start.

---

## Slide 18: Where the pause image comes from

*Main narration 15:00 (first half)*

So where does that image come from? By default, containerd pulls the sandbox image from its registry the first time a node needs it, then keeps it cached for every Pod after.

---

## Slide 19: No registry access? Where the image can come from

*Main narration 15:00 (second half)*

On a restricted network, you have three ways to supply it: point the registry at an internal mirror, import the image tarball onto each node yourself, or point the sandbox image setting at an image in your own registry. Check your K3s version's docs for the exact keys before you rely on them.

---

## Slide 20: Part 02 teaser

*Main narration 15:30 to 16:00*

So: every Pod is a sandbox, anchored by a container you never created, and your containers join the namespaces that sandbox holds.

But there's something we skipped. Right after that namespace is created, it's nearly empty: just a loopback that isn't even up. No eth0. No IP. So who gives it one? Not Kubernetes. That job belongs to the CNI plugin. In the next part, we run one by hand and watch it build a Pod's network from nothing.
