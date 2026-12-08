# The Container You Never Created
## YouTube Metadata

---

## Title Options

### Primary (recommended)

**What Is the Pause Container in Kubernetes? (The Hidden Container in Every Pod)**

### Alternatives

1. **Every Kubernetes Pod Has a Hidden Container (Here's How to Find It)**
   - Curiosity-first; the "you never created it" hook.
2. **Kubernetes Pause Container Explained: Sandbox, Namespaces and the Pod IP**
   - Keyword-dense; targets the search for "pause container".
3. **Why Your Pod IP Changes: The Sandbox Nobody Tells You About**
   - Problem-first; ties the lesson to a real symptom.
4. **crictl pods vs crictl ps: Where Did the Pause Container Go?**
   - Targets people who noticed the mismatch.

### SEO Notes

- Primary keywords: `kubernetes pause container`, `what is pause container`,
  `pod sandbox`, `crictl pods`, `pod network namespace`
- Secondary: `FailedCreatePodSandBox`, `shareProcessNamespace`, `containerd
  sandbox`, `pod ip changes`
- Part 01 of a 4-part series; the first title above is the one to A/B.

---

## Thumbnail Concept

**Layout:** a Pod drawn as a box labelled `1/1`, with a faint second container
inside it, glowing red and labelled `pause`.

- Top text, bold yellow: **"WHAT DID YOU NOT CREATE?"**
- Bottom banner: "THE HIDDEN CONTAINER IN EVERY POD"

**Alternative:** `kubectl` output (`1/1`) on the left, `crictl pods` with an
extra highlighted row on the right.

---

## YouTube Description

```
What Is the Pause Container in Kubernetes? (The Hidden Container in Every Pod)

You ran one container. kubectl says 1/1. But on the node, the container runtime created a second one first, a container you never wrote in any YAML, never saw in any event, and that every Pod in your cluster has: the pause container.

In this episode we find it, catch it being created, take it apart, and break things to show what a Pod's IP really belongs to.

We cover:
• What a Pod sandbox is, and why kubectl never shows it
• Finding the sandbox and the pause container with crictl and containerd
• Catching the pause container being created, before your own container
• Anatomy: the process tree, the tiny image, why there is no shell
• What containers in a Pod share (network, IPC, hostname) and what they don't (PID, filesystem)
• Proof of shared localhost with a two-container Pod
• shareProcessNamespace: making /pause visible as PID 1, and its second job (reaping zombies)
• Killing the app container vs stopping the sandbox: why the Pod IP survives one and not the other
• The hidden cost of one pause per Pod, and the FailedCreatePodSandBox failure mode

All of it runs live on a 3-node K3s cluster with Prometheus and Grafana. Everything is in the repo; the kill experiments are confined to a throwaway namespace.

⏱ Timestamps:
0:00  - One container, two processes
1:00  - Where is it? crictl pods vs crictl ps
3:30  - Catching the pause container being born
6:30  - Anatomy: process tree, no shell
9:00  - What a Pod shares (namespaces, localhost, shared PID)
11:30 - Break it: the Pod IP belongs to the sandbox
14:00 - The hidden cost and FailedCreatePodSandBox
15:30 - Next: who gives that namespace an IP?

🔗 Next in this series: Part 02, A Pod Gets Its Network (the CNI, run by hand)

🛠 Lab: 3-node K3s on Proxmox. All manifests, scripts and the lab guide are in the repo.

If this was helpful, subscribe: we go under the hood every time.

#Kubernetes #PauseContainer #Containers
```

### Short Description (Shorts / social)

```
Every Kubernetes Pod has a hidden container you never created. We catch it being born, take it apart, and show why the Pod's IP dies with it. 🕵️

Full episode: [link]
#Kubernetes #Containers
```

---

## Hashtags

```
#Kubernetes #PauseContainer #Containers #containerd #crictl #K3s #SRE #DevOps #LearnKubernetes #CloudNative #PodNetworking #KubernetesInternals
```

---

## Backend Metadata

### Tags
```
kubernetes pause container, what is pause container, pod sandbox, crictl pods, crictl ps, containerd, pod network namespace, shareProcessNamespace, FailedCreatePodSandBox, pod ip changes, kubernetes internals, k3s, sre, devops
```

### Series
Kubernetes Under the Hood, Networking Arc, Part 01

### Estimated Duration
~16 minutes

### Captions/Subtitles
Full narration → .srt; auto-translate to Spanish, Portuguese, French, German, Hindi

---

*End of Metadata*
