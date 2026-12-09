# Crossplane Getting Started — Infrastructure as Kubernetes APIs
## Lab Guide & Runbook

> **Episode 1 of the Crossplane series.**
> Terraform automates creating infrastructure. Crossplane *runs* it —
> controllers that reconcile your databases, buckets, namespaces and
> cloud resources forever, from the same API server that runs your pods.
> In this episode we install it, fight it, and then use it to publish
> our own platform API.

**Quick demo:** `make demo-ep01` (guided, interactive) · **Cleanup:** `make cleanup-ep01`

**Two ways to run this demo:**

- **Guided (make)** — `make demo-ep01` runs the whole demo with pauses
  between steps (every command is printed as it runs). Every phase also has
  its own target (`make xp-core`, `make xp-provider`, `make demo-ep01-step
  STEP=2`, ...) — each section below shows its **Make** and **Manual** form
  side by side. Both do the same thing.
- **Manual, section by section** — follow Sections 7–17 below and run each
  command by hand. Better for recording: you control the camera timing at
  every step, pause to explain, and can re-take any section without
  rerunning the whole script. **Every command the script runs is in this
  guide.**

All manual commands assume you are in the repo root
(`crossplane-series/`) with the lab kubeconfig exported:

```bash
cd ~/Proxmox/homeops/crossplane-series
export KUBECONFIG="$HOME/.kube/config-k8suth"
```

---

## Table of Contents

- [Crossplane Getting Started — Infrastructure as Kubernetes APIs](#crossplane-getting-started--infrastructure-as-kubernetes-apis)
  - [Lab Guide \& Runbook](#lab-guide--runbook)
  - [Table of Contents](#table-of-contents)
  - [1. Episode Overview](#1-episode-overview)
  - [2. Learning: What You'll Be Able To Do](#2-learning-what-youll-be-able-to-do)
  - [3. Lab Architecture](#3-lab-architecture)
  - [4. Prerequisites](#4-prerequisites)
    - [One-time install of the series components](#one-time-install-of-the-series-components)
  - [5. Concept Deep-Dive A — The Problem, and Two Mental Models](#5-concept-deep-dive-a--the-problem-and-two-mental-models)
    - [The problem with infrastructure-as-a-pipeline](#the-problem-with-infrastructure-as-a-pipeline)
    - [The control plane model](#the-control-plane-model)
    - [Where each model wins (preview — full verdict in Section 17)](#where-each-model-wins-preview--full-verdict-in-section-17)
  - [6. Concept Deep-Dive B — Crossplane's Building Blocks](#6-concept-deep-dive-b--crossplanes-building-blocks)
    - [Packages (things you *install*)](#packages-things-you-install)
    - [Resources (things you *create*)](#resources-things-you-create)
    - [The vocabulary map (Terraform → Crossplane)](#the-vocabulary-map-terraform--crossplane)
  - [7. Install Crossplane Core](#7-install-crossplane-core)
  - [8. What Just Got Installed — a Tour](#8-what-just-got-installed--a-tour)
  - [9. Install a Provider (and what a provider actually IS)](#9-install-a-provider-and-what-a-provider-actually-is)
  - [10. Credentials: ProviderConfig and InjectedIdentity](#10-credentials-providerconfig-and-injectedidentity)
  - [11. Your First Managed Resources](#11-your-first-managed-resources)
  - [12. The Reconcile Loop — Watch It Work (Drift Fight)](#12-the-reconcile-loop--watch-it-work-drift-fight)
  - [13. Control the Lifecycle (updates, deletionPolicy, orphan vs delete)](#13-control-the-lifecycle-updates-deletionpolicy-orphan-vs-delete)
  - [14. Publish Your Own API — the XRD](#14-publish-your-own-api--the-xrd)
  - [15. The Composition — a Recipe Made of Functions](#15-the-composition--a-recipe-made-of-functions)
  - [16. Use the API — Create, Trace, Update, Delete a WebApp](#16-use-the-api--create-trace-update-delete-a-webapp)
  - [17. Crossplane vs Terraform — the Full Comparison](#17-crossplane-vs-terraform--the-full-comparison)
  - [18. Cleanup / Reset](#18-cleanup--reset)
  - [Troubleshooting](#troubleshooting)
  - [Appendix A — Crossplane v1 vs v2 (why old tutorials mislead)](#appendix-a--crossplane-v1-vs-v2-why-old-tutorials-mislead)
  - [Appendix B — Glossary](#appendix-b--glossary)

---

## 1. Episode Overview

This is the *getting started* episode, and we treat that seriously: by the
end you will have touched every core Crossplane concept, on a real cluster,
with your own hands.

The arc:

1. **Install** Crossplane into the existing K3s lab (one Helm release)
2. **Understand packages** — install a provider and composition functions,
   and see that they are CRDs + controllers, delivered as images
3. **Manage a resource** — a namespace and ConfigMap via provider-kubernetes,
   with zero credentials
4. **Fight the control plane** — delete things behind its back, watch it heal
5. **Own the lifecycle** — update specs, learn `deletionPolicy` (orphan vs delete)
6. **Publish an API** — XRD + Composition → a new `kind: WebApp` that any
   team can create, which composes a whole environment
7. **Operate it** — trace, debug, clean teardown
8. **Judge it** — the honest Crossplane-vs-Terraform comparison

| What you keep from this episode | Where |
|---|---|
| A running Crossplane v2 in the lab | `crossplane-system` namespace |
| A working provider with no credentials | provider-kubernetes + InjectedIdentity |
| Your own platform API | XRD `webapps.demo.crossplane.io` + Composition `webapp-standard` |
| A repeatable demo | `make demo-ep01` / this guide |

## 2. Learning: What You'll Be Able To Do

By the end of this episode you can:

- Explain the difference between a **pipeline** (Terraform: plan → apply →
  exit) and a **control plane** (Crossplane: controllers reconcile forever)
- Explain why Crossplane has **no state file**, and what it uses instead
  (the API server + level-triggered reconciliation)
- Name the three Crossplane **package types** (Provider, Function,
  Configuration — and what each delivers)
- Install Crossplane and a provider, and explain the **conditions**
  (`Installed`, `Healthy`) you watched along the way
- Read a **managed resource** spec (`forProvider`, `providerConfigRef`,
  `deletionPolicy`) and its conditions (`Ready`, `Synced`)
- Explain **drift** in both worlds, and demonstrate Crossplane healing it live
- Choose between `deletionPolicy: Delete` and `Orphan` and say when each fits
- Explain what an **XRD** is, what a **Composition** is, and what a
  **composition function** pipeline does
- Create, trace, update, and safely delete a **composite resource** (WebApp)
- Debug Crossplane: `crossplane beta trace`, provider logs, events, conditions
- Make the **Crossplane vs Terraform** call for a given team, honestly

## 3. Lab Architecture

Same 3-node K3s cluster as the under-the-hood series (Terraform built it —
keep that irony in your pocket for segment 17):

```
                     ┌────────────────────────────────────┐
                     │  master (192.168.1.81, pve4)       │
                     │  K3s server (API + etcd + sched)  │
                     │  crossplane core pod               │
                     │  provider-kubernetes pod           │
                     │  function pods (×2)                │
                     └────────────────────────────────────┘
                          ▲                ▲
             reconcile    │   reconcile    │   reconcile
             (namespace)  │  (configmap)  │   (WebApp XR)
                          │                │
        ┌─────────────────┴───┐   ┌───────┴──────────────┐
        │  worker-1 (.82, pve2)│   │  worker-2 (.83, pve3) │
        │  demo pods            │   │  demo pods            │
        └───────────────────────┘   └──────────────────────┘

  crossplane-system namespace:
    crossplane         — core controllers + package manager
    provider-kubernetes— watches Object resources, talks to the API server
                         (in this episode: as its own ServiceAccount)
    function-p&t       — used ONLY when a WebApp is being composed
    function-auto-ready— marks the WebApp Ready when composed resources are
```

Three controller loops to keep straight in your head (and on camera):

1. **Core Crossplane** — watches `Provider`/`Function` packages and XRD
   definitions (installs/uninstalls them)
2. **Provider controller** — watches managed resources (`Object`s) and makes
   reality match them
3. **Composite/Composition controller** — watches WebApp XRs and, when one
   appears, runs the function pipeline to create composed resources — which
   are themselves watched by loop 2. **A chain of loops.**

## 4. Prerequisites

- The under-the-hood lab is up: `cd ../k8s-under-the-hood && make verify`
- `kubectl` matching the lab's K3s minor, `helm` v3.14+
- `crossplane` CLI v2 — install with
  `curl -sL "https://raw.githubusercontent.com/crossplane/crossplane/main/install.sh" | sh`
  (then move the binary onto your `PATH`). Used for `crossplane beta trace`
  and offline rendering; the demo degrades gracefully if it's missing, but
  install it
- Internet from controller (`charts.crossplane.io`) and from nodes
  (`xpkg.upbound.io`, ghcr.io)
- Versions pinned in `lab/versions.env` — check them before recording:
  `helm search repo crossplane-stable/crossplane --versions | head -3`

> **Manifest/version caveat:** this guide targets **Crossplane v2**
> (XRD `apiextensions.crossplane.io/v2`, namespaced XRs, `mode: Pipeline`
> compositions; packages stay on `pkg.crossplane.io/v1`). If your installed
> chart is a different minor, dry-run everything offline first:
> `crossplane render episodes/01-getting-started/manifests/04-webapp.yaml episodes/01-getting-started/manifests/03-composition.yaml lab/providers/40-functions.yaml`
> (use `crossplane beta render` on older CLIs).
> Fix schema mismatches *before* recording, never live.

### One-time install of the series components

Guided:

```bash
make crossplane-install   # everything in Sections 7, 9, 10, 15 (functions) + waits
make verify               # health check
```

Or one phase at a time (identical to the manual sections):

```bash
make xp-core              # Section 7
make xp-provider          # Section 9
make xp-providerconfig    # Section 10
make xp-functions         # Section 15 (functions)
```

Manual — Sections 7, 9, 10, 15 below, every command spelled out.

---

## 5. Concept Deep-Dive A — The Problem, and Two Mental Models

*(No terminal for this section — diagram + narration. Scripts: narration.md Phase 2–3.)*

### The problem with infrastructure-as-a-pipeline

Terraform's workflow, honestly stated:

```
human → terraform plan → review → terraform apply → [state file updated] → done
        └── one shot. The world is now correct... until it isn't.
```

Three structural consequences:

1. **The state file is the source of truth, and it's a liability.** Lock it
   (team collisions), store it (S3/backends), back it up, never commit it,
   and pray nobody edits a resource in the console (drift!). Every team
   eventually writes "run `terraform plan` in CI and alert on exit code 2" —
   reinventing a drift detector as a cron job.
2. **Correctness ends when the apply ends.** Nothing is watching. A console
   click, a helpful teammate's `kubectl edit`, a failed half-apply — the
   pipeline doesn't know until the next plan.
3. **The consumer reads Terraform.** Modules hide complexity, but the
   developer still writes HCL, still needs provider credentials, still
   waits for a pipeline. Your platform is files, not an API.

### The control plane model

Crossplane's answer — and it's the same answer Kubernetes itself gives:

```
human → kubectl apply → API server (etcd) → controllers watch → reconcile →
        └── forever. Desired state is stored, observed, and ENFORCED continuously.
```

- **Desired state lives in the API server.** No separate state file —
  `kubectl get` *is* `terraform state list`. etcd already solved storage,
  watch, and audit.
- **Controllers are level-triggered.** They don't respond to *events*
  ("someone ran apply"); they respond to *state* ("actual ≠ desired"). This
  is Episode-1-of-K8s material: it's the Deployment controller, applied to
  infrastructure. If you've seen the control-loop Short, you already know
  the pattern — Crossplane just points it at more things.
- **The product is an API.** Your platform team publishes `kind: WebApp`;
  consumers write 9 lines of YAML and get a compliant environment. No HCL,
  no credentials, no pipeline to babysit.

> **The one-sentence version for the camera:**
> *"Terraform automates the creation of infrastructure. Crossplane runs
> infrastructure the way Kubernetes runs pods: a control loop that never
> stops enforcing what you asked for."*

### Where each model wins (preview — full verdict in Section 17)

| | Pipeline (Terraform) | Control plane (Crossplane) |
|---|---|---|
| One-shot big builds | excellent | possible, awkward |
| Ongoing ops with drift protection | bolted-on (cron plan) | the entire design |
| Consumer experience | HCL + creds + CI | `kubectl apply` + RBAC |
| Maturity/ecosystem | 15+ years, huge registry | younger; cloud coverage patchy |

## 6. Concept Deep-Dive B — Crossplane's Building Blocks

*(Diagram + narration. Everything below appears live in Sections 7–16.)*

Three package kinds + two resource families. That's the whole vocabulary.

### Packages (things you *install*)

| Package kind | What it delivers | Example in this episode |
|---|---|---|
| `Provider` | CRDs for a *remote* API + the controller(s) to manage them + a ServiceAccount for the provider pods | `provider-kubernetes` → gives you `kind: Object` |
| `Function` | A container that runs one step of a composition pipeline | `function-patch-and-transform`, `function-auto-ready` |
| `Configuration` | A bundle: XRDs + Compositions + providers, installable in one shot | (not used in Ep 1 — Season 3) |

A package is "just an OCI image + a package manifest". When you `kubectl
apply` a `Provider`, the core package manager pulls the image, extracts the
CRDs out of it, creates the provider's Deployment and ServiceAccount, and
reports progress in the Provider's **status conditions** (`Installed`,
`Healthy`). You will watch all of this happen.

### Resources (things you *create*)

| Resource family | Managed by | What it is |
|---|---|---|
| **Managed resources (MRs)** | provider controllers | A *direct* mapping to one remote object. `Object` → one namespace/ConfigMap. `Bucket` → one S3 bucket. Terraform-resource equivalent. |
| **Composite resources (XRs)** | composition controller | An *abstraction*: one custom resource (WebApp) that composes many resources (namespace + deployment + service + configmap). Terraform has no equivalent — the closest is a module, but modules aren't APIs. |

### The vocabulary map (Terraform → Crossplane)

| Terraform | Crossplane | Difference that matters |
|---|---|---|
| provider block (credentials) | `ProviderConfig` | a resource in the API, swappable per-MR |
| resource block | managed resource (MR) | reconciled forever, not once |
| state file | the API server | already solved by etcd |
| module | XRD + Composition | module = files you call; XRD = an API you publish |
| `terraform plan` | `kubectl diff` / `crossplane render` | render works fully offline |
| `terraform apply` | `kubectl apply` | and then it *keeps applying*, continuously |
| `terraform destroy` | `kubectl delete` (respecting `deletionPolicy`) | per-resource orphan vs delete choice |

---

## 7. Install Crossplane Core

**Make:** `make xp-core` (or `make crossplane-install` for all install phases).

**Manual:**

```bash
# 1. Add the Helm repo (official charts)
helm repo add crossplane-stable https://charts.crossplane.io/stable
helm repo update

# 2. Install — pinned to the version in lab/versions.env
helm upgrade --install crossplane crossplane-stable/crossplane \
  --namespace crossplane-system --create-namespace \
  --version "$(grep CROSSPLANE_CHART_VERSION lab/versions.env | cut -d'"' -f2)" \
  --wait --timeout 5m
```

What this did:

- Created the `crossplane-system` namespace
- Installed ~40 CRDs — the *Crossplane language itself*: `Provider`,
  `Function`, `ProviderConfig` (generic), plus the XRD/Composition machinery
- Started the `crossplane` controller Deployment (the package manager +
  core reconcilers) — on this lab it lands on the master with everything else

Check the version agreement (CLI major.minor should match):

```bash
crossplane version
kubectl get deployment -n crossplane-system crossplane -o \
  jsonpath='{.metadata.labels.app\.kubernetes\.io/version}'
```

> **On camera:** "One Helm release. Everything else in this episode —
> providers, functions, our platform API — arrives as *packages* through
> the package manager we just installed. Crossplane bootstraps itself."

## 8. What Just Got Installed — a Tour

**Make:** `make demo-ep01-step STEP=0` (or `make verify`).  **Manual:**

```bash
kubectl get pods -n crossplane-system
# NAME                          READY   STATUS    AGE
# crossplane-5f8db7b4c4-x2k8p   1/1     Running  2m
# (crossplane-rbac-manager-...  1/1     Running  2m   <- if rbac.enabled)

# How much of the K8s API is now Crossplane?
kubectl get crd | grep -c crossplane

# The core object types — point at these one by one:
# Present only after `make crossplane-install` (or Sections 9, 10, 15 by hand).
# On a core-only install these are all empty:
kubectl get providers
kubectl get functions
kubectl get providerconfigs.kubernetes.crossplane.io
```

> **On camera:** "Notice what ISN'T here: no state file, no CLI daemon, no
> database. Crossplane is controllers + CRDs — the same pattern as every
> operator you've ever installed. The novelty is only in what it points at."

## 9. Install a Provider (and what a provider actually IS)

Guided: `make crossplane-install` runs steps a–c below, then waits on health.

### The concept first (say this before typing)

Crossplane core is deliberately ignorant of every infrastructure API on
Earth. It knows two jobs: install packages, and manage the lifecycle of what
they define. Everything useful arrives as a **provider package** — an OCI
image that ships three things:

| Part of a provider | What it is | Where you'll see it today |
|---|---|---|
| **Vocabulary** | CRDs: new resource kinds + schema | `kind: Object` appears in `kubectl get crd` |
| **Workers** | controllers that watch + act | a new Deployment in `crossplane-system` |
| **Identity** | pods + service account they run as | the SA we pin + RBAC-bind below |

> Phone analogy for the camera: core = the OS; providers = apps. "Crossplane
> manages AWS" is really "provider-aws, installed into Crossplane, manages
> AWS." One control plane, any number of languages.

### The order is a security principle: identity *before* code

```bash
# a. Runtime config — pin the provider's ServiceAccount NAME
#    (predictable, so the RBAC binding can target it)
kubectl apply -f lab/providers/10-runtime-config.yaml

# b. RBAC — grant that SA its powers, before the workers exist
kubectl apply -f lab/providers/20-rbac.yaml

# c. The package itself — now it can only boot into power you already scoped
kubectl apply -f lab/providers/00-provider.yaml
```

**Why this order matters:** never let a provider's workers start with more
privilege than you planned. Today's role is broad (teaching lab); in
production, scope the ClusterRole to exactly the kinds the provider manages.
*The provider is exactly as powerful as the role you give it* — that's a
feature, not a caveat.

### Watch the package manager work

```bash
kubectl get provider provider-kubernetes -w
```

```
PACKAGE                        INSTALLED   HEALTHY
provider-kubernetes:v1.0.0     True        True
```

The two conditions are a built-in diagnostic — teach them explicitly:

| Condition | Meaning | If it's stuck, suspect |
|---|---|---|
| `Installed` | image pulled; CRDs extracted + applied; runtime deployed | registry/network/version tag |
| `Healthy` | controllers up, connected, serving | crash-looping, **identity/RBAC problems** |

"Which word is stuck" is half of Crossplane debugging before running
anything else.

### Prove all three parts arrived

```bash
# vocabulary — the CRDs came OUT of the package image:
kubectl get crd | grep kubernetes.crossplane.io
kubectl explain object                       # schema shipped inside the image

# workers — the provider's controllers, watching for Objects right now:
kubectl get deployments -n crossplane-system
kubectl get pods -n crossplane-system -o custom-columns=\
  NAME:.metadata.name,SA:.spec.template.spec.serviceAccountName
```

> **On camera:** "I never wrote a CRD for namespaces-as-managed-resources.
> I installed a provider, and the cluster's API grew new words — from an
> image pull. That's what 'provider' means: vocabulary, workers, identity,
> arriving as one unit."

## 10. Credentials: Identity, All the Way to the Cloud

### The question every API asks: *who's asking?*

The provider's controllers create objects **in this cluster**, and the API
server authenticates them exactly like it authenticates your kubectl. So
before it can act, the provider needs an identity — that's the ProviderConfig.

### 90-second mechanics: how pods authenticate at all

- Your kubectl presents *your* kubeconfig credentials.
- A pod has no kubeconfig. Kubernetes projects a **service-account token**
  into every pod (mounted volume, well-known path), minted via the
  TokenRequest API and rotated automatically by the kubelet.
- When the provider's controller calls the API server, it presents that
  token → "you are the `provider-kubernetes` SA" → it may do exactly what
  RBAC allows that SA to do.
- Token in, authority out. No magic — and no secrets to manage.

### InjectedIdentity — "use the identity you already have"

```bash
kubectl apply -f lab/providers/30-provider-config.yaml
kubectl get providerconfigs.kubernetes.crossplane.io
```

The file (show it — it's tiny on purpose):

```yaml
apiVersion: kubernetes.crossplane.io/v1alpha1
kind: ProviderConfig
metadata:
  name: default
spec:
  credentials:
    source: InjectedIdentity
```

`InjectedIdentity` = **the provider uses its own pod's service account** —
the one we named (Section 9a) and RBAC-bound (Section 9b) *before* it existed. For
managing things in your own cluster, the identity already exists; making a
Secret to hold it would just be one more thing to leak.

### The question that matters for production: how does a provider reach the CLOUD?

A service-account token is a Kubernetes thing — AWS has never heard of it.
When provider-aws creates a bucket, AWS wants *AWS credentials*. Two
patterns (know both, and when to use each):

**Pattern 1 — static credentials in a Secret** (works everywhere, today):

```yaml
spec:
  credentials:
    source: Secret
    secretRef:
      name: aws-creds        # a Secret with the IAM user's access keys
      key: key
```

Simple and universal — but the key is **long-lived**: a copy of power
sitting in a Secret that must be rotated on a schedule, forever.

**Pattern 2 — Workload Identity / OIDC federation** (no credentials stored
at all — the production pattern):

1. Register your **cluster** with the cloud as an OIDC identity provider
   ("I will trust tokens signed by this cluster")
2. Annotate the provider's service account with the cloud role it maps to
3. The provider's controller presents its service-account token; the cloud
   **exchanges it via OIDC federation for short-lived cloud credentials**

Keys are minted on demand and expire in hours; nobody ever stores one.
On EKS this is **IRSA**, on GKE **Workload Identity Federation**, on
AKS/self-managed it's plain OIDC federation — same idea, different names.
And from the ProviderConfig's point of view it *looks like* InjectedIdentity
("use my own identity") because federation does the translation — the
homelab pattern is the production pattern.

| Source | When | Secret stored? |
|---|---|---|
| `InjectedIdentity` | in-cluster targets; cloud via Workload Identity/IRSA | no |
| `Secret` | cloud keys on any cluster (classic) | yes — rotate on schedule |
| `Environment` | creds via provider pod env (IRSA-style) | no (injected) |
| `FileSystem` | mounted credential files | no (mounted) |

### The indirection IS the design

```
managed resource ──providerConfigRef──▶ ProviderConfig ──▶ actual identity
  (I want a bucket)                        (how to auth)      (SA / Secret / OIDC role)
```

Because identity is a **resource in the API** — addressable, swappable,
auditable — you get three things pipelines can't give you:

1. **Separation of powers** — platform team holds the ProviderConfig; app
   teams only reference it by name. Power without ever seeing the secret.
2. **Multiple identities, one cluster** — `prod` and `sandbox` configs →
   different cloud accounts; a one-line `providerConfigRef` retargets a
   resource between worlds.
3. **Central rotation** — update one Secret; every resource using that
   config picks it up on the next reconcile. No pipelines to rerun.

> **Why the name `default`:** if a managed resource omits
> `providerConfigRef`, the provider looks for a config named exactly
> `default`. Real platforms run a dozen configs and never use it — but
> nothing breaks the day you forget to reference one.

> **On camera (the closing line for this section):** "The most powerful
> thing in this episode is the thing I didn't have to type — zero secrets
> on screen, and the same pattern scales to AWS with no long-lived keys
> at all."

## 11. Your First Managed Resources

**Make:** `make demo-ep01-step STEP=1`.  **Manual:**

```bash
kubectl apply -f episodes/01-getting-started/manifests/01-managed-resources.yaml
```

The manifest (read it on camera — every field is a teaching beat):

```yaml
apiVersion: kubernetes.crossplane.io/v1alpha2
kind: Object
metadata:
  name: demo-team-a-welcome
spec:
  providerConfigRef:
    name: default            # which credentials (Section 10)
  forProvider:
    manifest:                # the ACTUAL object — like a resource block body
      apiVersion: v1
      kind: ConfigMap
      metadata:
        name: welcome
        namespace: demo-team-a
      data:
        message: "Provisioned by Crossplane, not by a human"
```

Watch the provider take ownership:

```bash
kubectl get objects.kubernetes.crossplane.io
# NAME                 READY   SYNCED   AGE
# demo-team-a           True    True
# demo-team-a-welcome   True    True

# The real thing, proving Crossplane did it:
kubectl get ns demo-team-a
kubectl -n demo-team-a get configmap welcome -o yaml | head -20
```

**Anatomy — every managed resource in Crossplane looks like this:**

| Field | Meaning |
|---|---|
| `spec.forProvider` | desired state of the *remote* object — the resource block body |
| `spec.providerConfigRef` | which credentials to act as |
| `status.atProvider` | what the provider *observed* — Crossplane's `terraform show` |
| `status.conditions` | `Ready` (is it usable?), `Synced` (last reconcile succeeded?) |

**The two conditions you'll read forever:**

- **`Synced: True`** — the last reconcile loop succeeded (observed +
  updated). `False` = the provider errored; `kubectl describe` for the event.
- **`Ready: True`** — the resource is *usable* (an S3 bucket Ready ≠ created;
  it means endpoints resolve). Some MRs are Ready-but-not-yet-Synced and
  vice versa — always check both.

Show the ownership marks Crossplane left on the *managed resource* (not on
the ConfigMap — the ConfigMap only records the provider as its field manager):

```bash
kubectl get object demo-team-a-welcome -o jsonpath='{.metadata.annotations}'
# crossplane.io/external-name, external-create-succeeded, ...
kubectl -n demo-team-a get configmap welcome -o jsonpath='{.metadata.managedFields[*].manager}'
# provider-kubernetes/demo-team-a-welcome
```

> **On camera:** "`forProvider` is the only thing I wrote. `atProvider` and
> the conditions are Crossplane writing back what it found. Spec goes down,
> status comes up — the oldest contract in Kubernetes."

## 12. The Reconcile Loop — Watch It Work (Drift Fight)

**Make:** `make demo-ep01-step STEP=2` (runs all three attacks, with pauses).  **Manual:** below.

Theory first (30 seconds, then prove it):

- The provider doesn't watch *your apply* — it watches the **Object** in
  etcd, and periodically compares it against reality.
- The loop is **level-triggered**: "is actual == desired?" — it doesn't care
  *how* they diverged. Console click, colleague's kubectl, provider bug —
  same reaction: fix it.
- Frequency: provider-kubernetes detects drift by **polling** each
  resource. Its default interval is long (minutes), so this lab sets
  `--poll=30s` in `lab/providers/10-runtime-config.yaml`. Measured on this
  lab: a deleted ConfigMap healed in ~10s; edits revert within one poll.
- **Provider version matters.** This lab pins provider-kubernetes
  **v1.2.0**, where server-side apply is on by default and drift is
  detected on the fields in `forProvider.manifest`. Older versions
  (e.g. v1.0.0) only compare against the `last-applied-configuration`
  annotation, so a `kubectl patch` edit is **never reverted** (delete still
  heals).

The demo — do it by hand, it's better live:

```bash
# 1. Sabotage: delete the ConfigMap behind the control plane's back
kubectl -n demo-team-a delete configmap welcome

# 2. It's gone. Terraform would now be silent until the next plan.
kubectl -n demo-team-a get configmap welcome
# Error from server (NotFound)

# 3. Poll and watch the heal (usually < 60s)
while ! kubectl -n demo-team-a get configmap welcome &>/dev/null; do
  echo "healing..."; sleep 5
done
kubectl -n demo-team-a get configmap welcome
```

Now the sneakier drift — someone *edits* instead of deleting:

```bash
# 1. Hand-edit the ConfigMap's data
kubectl -n demo-team-a patch configmap welcome \
  -p '{"data":{"message":"edited by a human, defiantly"}}'

# 2. Wait for the next reconcile, then check:
kubectl -n demo-team-a get configmap welcome -o jsonpath='{.data.message}'
# ... back to "Provisioned by Crossplane, not by a human"

# 3. Show the evidence trail in the managed resource:
kubectl describe object demo-team-a-welcome | tail -20   # events: reconcile after update
```

**Delete the managed resource and the real one goes with it:**

```bash
kubectl delete object demo-team-a-welcome
kubectl -n demo-team-a get configmap welcome    # NotFound — cascade
```

> **On camera:** "Three attacks — delete, edit, delete-the-MR — three
> correct responses: recreate, revert, cascade-delete. That's a level-
> triggered control loop. Terraform's answer to all three is 'run plan and
> find out'."

## 13. Control the Lifecycle (updates, deletionPolicy, orphan vs delete)

**Make:** none — this phase is manual-only (the commands below are the whole demo).

**Updates** propagate like everything else:

```bash
# Change desired state on the MR...
kubectl patch object demo-team-a --type merge \
  -p '{"spec":{"forProvider":{"manifest":{"metadata":{"labels":{"team":"a"}}}}}}'

# ...watch it appear on the real namespace
kubectl get ns demo-team-a --show-labels
```

**`deletionPolicy`** decides what happens to the *real* object when the MR is
deleted:

```yaml
spec:
  deletionPolicy: Delete   # default — delete the real object (what you saw in Section 12)
  # deletionPolicy: Orphan — delete the MR, keep the real object
```

| Policy | When |
|---|---|
| `Delete` (default) | infra that belongs to the control plane — test namespaces, demo buckets |
| `Orphan` | adopting existing infra, migration periods, "break glass" resources |

Demo orphaning (fast, visual):

```bash
# Recreate the ConfigMap MR, but orphaning
kubectl apply -f - <<'EOF'
apiVersion: kubernetes.crossplane.io/v1alpha2
kind: Object
metadata:
  name: demo-team-a-welcome
spec:
  providerConfigRef: {name: default}
  deletionPolicy: Orphan
  forProvider:
    manifest:
      apiVersion: v1
      kind: ConfigMap
      metadata: {name: welcome, namespace: demo-team-a}
      data: {message: "orphan me"}
EOF

kubectl delete object demo-team-a-welcome
kubectl -n demo-team-a get configmap welcome    # still there — orphaned
kubectl -n demo-team-a delete configmap welcome # clean up by hand
```

> **Note:** `managementPolicies` (beta) is the newer, finer-grained
> replacement for `deletionPolicy`; when both are set, non-default
> `managementPolicies` win. This episode sticks with `deletionPolicy`.

## 14. Publish Your Own API — the XRD

### The concept first

A Kubernetes API is three things: **group** (the namespace of names — `apps`,
`batch`), **kind** (the noun — Deployment, CronJob), and **schema** (fields,
types, defaults, requirements). Every API you use daily is somebody's
published opinion. An XRD is *yours* — you join the "committee": `demo.crossplane.io`
sits in the catalog next to `apps` and `batch`.

Guided: covered by `make demo-ep01` step 3. Manual:

```bash
kubectl apply -f episodes/01-getting-started/manifests/02-xrd.yaml
kubectl get crd webapps.demo.crossplane.io
kubectl explain webapp --api-version=demo.crossplane.io/v1alpha1
```

### The teaching beats (in order)

1. **`group: demo.crossplane.io`** — your own API group. You are an API author now.
2. **`scope: Namespaced`** — a v2 feature: XRs live in namespaces, so teams can
   own, RBAC-scope, and quota them.
3. **`versions` + `referenceable: true`** — your contract. v1alpha1 today,
   beta and v1 later, without breaking consumers. APIs grow up in public.
4. **`kubectl explain webapp`** — the schema you authored is now *documentation*,
   generated. Consumers discover the API the same way they discover everything else.

### Validation for free (the beat people never demo — do it live)

The schema isn't documentation — it's **enforcement, at admission**:

```bash
kubectl apply -f - <<EOF
apiVersion: demo.crossplane.io/v1alpha1
kind: WebApp
metadata: {name: broken}
spec:
  replicas: "banana"
EOF
# error: spec.replicas in body must be of type integer: "banana"
```

Rejected instantly — before any controller runs, before anything is created.
No validation webhook, no admission controller, no code. For a platform with
forty teams creating WebApps, that's the difference between "please read
the docs" and "the API won't let you be wrong."

### The pregnant pause (do this on camera)

```bash
kubectl apply -f - <<EOF
apiVersion: demo.crossplane.io/v1alpha1
kind: WebApp
metadata: {name: inert, namespace: default}
spec: {slug: inert}
EOF
# accepted... and nothing happens. No meaning yet.
```

Stored, validated, watched — and completely inert. The XRD published a word;
nothing defines what the word *means* yet. That separation — published API in
front, swappable implementation behind — is the core platform pattern.
(Delete `webapp/inert` before moving on.)

## 15. The Composition — a Pure Function for Your Platform

### Get your bearings first: three files, three roles

| File | What it is | Its job |
|---|---|---|
| `manifests/02-xrd.yaml` | the XRD | *publishes* the API — `kind: WebApp` + schema (Section 14) |
| `manifests/03-composition.yaml` | the Composition | *defines the meaning* — the recipe (this section) |
| `manifests/04-webapp.yaml` | a WebApp | what a *consumer* writes — 9 lines (Section 16) |

Everything in this section lives in `03-composition.yaml`.

### The one-sentence mental model

> **A composition is a pure function: WebApp in, list of resources out.**

Same input → same output, every time. It never talks to the cluster, never
creates anything, never keeps state. In v2, compositions are **pipelines of
functions**, and the rule to keep above all others:

> **Functions render (return paperwork). Controllers create.**

### The top of the file: the pipeline

```yaml
spec:
  compositeTypeRef:
    apiVersion: demo.crossplane.io/v1alpha1
    kind: WebApp              # "I define what a WebApp means"
  mode: Pipeline
  pipeline:
    - step: patch-and-transform
      functionRef: {name: function-patch-and-transform}
      input:
        resources: [...]      # the recipe body — 4 resource recipes
    - step: automatically-mark-ready
      functionRef: {name: function-auto-ready}
```

### The recipe body: every resource entry = template + patches

Zoom into the FIRST entry in `resources` (the namespace). Every entry in the
file has this same two-part shape:

```yaml
- name: namespace
  base:                       # PART 1 — the template: ordinary K8s YAML...
    apiVersion: v1
    kind: Namespace
    metadata:
      name: placeholder       #   ...with a BLANK where the name goes
  patches:                    # PART 2 — the fill-in rules
    - type: FromCompositeFieldPath
      fromFieldPath: spec.slug     # look in the user's WebApp, at spec.slug
      toFieldPath: metadata.name   # copy it into the blank above
```

Read it as a sentence: *"when someone creates a WebApp, make a Namespace —
named after whatever they put in `spec.slug`."*

- **`base`** is plain Kubernetes YAML — except it has a `placeholder`
  where real values will go.
- **`patches`** wires user input into the blanks. One rule says exactly
  three things: copy-from-the-WebApp (`FromCompositeFieldPath`), *from*
  `spec.slug`, *to* `metadata.name`.

The other three entries are the same shape with more blanks, so more rules:
the Deployment copies `spec.slug` → namespace, `spec.replicas` → replicas,
`spec.image` → image (the Service and ConfigMap each copy `spec.slug`).

### Watch a render happen, by hand (do this on camera)

```
the user's WebApp:              the rule:                    the output:
  spec:                          from: spec.slug
    slug: payments-team          to:   metadata.name          apiVersion: v1
                                 (copy into the base)        kind: Namespace
                                                             metadata:
                                                               name: payments-team
```

`slug: payments-team` in → a complete Namespace out. **User input + template
+ patch rules = real resources.** And the composition didn't create it —
it produced the *YAML* for it.

### The full render sequence (fired whenever a WebApp is created)

```
Step 0  WebApp lands in etcd; composition controller starts a render
Step 1  patch-and-transform applies templates+patches to the WebApp
        -> RETURNS 4 filled-in resources ("paperwork")
Step 2  auto-ready defines the done-rule (all healthy -> WebApp Ready)
Step 3  controller DIFFS rendered vs cluster: create/update/delete
        -> status flows back up into the WebApp's conditions
```

Template, blanks, patch rules, render, diff, create — the whole machine.

### Why functions at all (the v2 story)

v1 baked patch-and-transform into Crossplane core — one dialect, fixed
forever. v2 made it a package interface: swap in `function-go-templating`
(Helm-style templates), `function-kcl`, or write your own in Go/Python — a
container implementing "resources in, resources out." Platform intelligence
is a pluggable, versioned component; Crossplane stays the boring engine.

### How a WebApp finds its composition

| Mechanism | Field | Use when |
|---|---|---|
| Explicit | `spec.compositionRef` (on the WebApp) | one-off override |
| By label | `spec.compositionSelector` | flavors ("small", "ha") |
| Default | `defaultCompositionRef` (on the XRD) | the normal path |

Default, select, or specify — the Kubernetes pattern.

### Install + apply, then the killer feature

```bash
# functions are packages — same install story as the provider (Section 9):
kubectl apply -f lab/providers/40-functions.yaml
kubectl get functions -w        # INSTALLED/HEALTHY, same conditions

kubectl apply -f episodes/01-getting-started/manifests/03-composition.yaml
kubectl get composition webapp-standard
```

**Offline render — `terraform plan`, minus the state file:**

```bash
crossplane beta render episodes/01-getting-started/manifests/04-webapp.yaml                             episodes/01-getting-started/manifests/03-composition.yaml
# all 4 composed resources, blanks filled — printed, no cluster involved
```

Purity is why this works: the CLI runs the same function containers locally,
feeds them a WebApp, shows the output. Put `crossplane render` in CI and
*unit-test your platform* on every PR — zero infrastructure required.

## 16. Use the API — Create, Trace, Update, Delete a WebApp

**Make:** `make demo-ep01-step STEP=4` (create) · `STEP=5` (update) · `STEP=6` (trace + delete).  **Manual:** below.

**Create — the payoff moment:**

```bash
# The team's namespace (platform-owned) — a namespaced WebApp lives in it:
kubectl apply -f episodes/01-getting-started/manifests/00-team-namespace.yaml

cat episodes/01-getting-started/manifests/04-webapp.yaml
# ~7 lines: kind, name, namespace, slug, replicas. That's ALL a developer writes.

kubectl apply -f episodes/01-getting-started/manifests/04-webapp.yaml
kubectl -n payments-team get webapp payments -w   # watch READY flip True
kubectl -n payments-team get all,cm               # the composed environment
```

**Trace — the dependency tree:**

```bash
crossplane beta trace webapp/payments -n payments-team
# NAME                                         SYNCED   READY   STATUS
# WebApp/payments (payments-team)              True     True    Available
# ├─ Deployment/webapp (payments-team)
# ├─ ConfigMap/webapp-config (payments-team)
# └─ Service/webapp (payments-team)
# (plain K8s children show no SYNCED/READY columns — only MRs do)
```

**Update — change the spec, watch it flow through:**

```bash
kubectl -n payments-team patch webapp payments --type merge -p '{"spec":{"replicas":4}}'
watch kubectl -n payments-team get deployment webapp
# replicas scales 2 -> 4. The patch pipeline copied spec.replicas into the
# Deployment template, the composite controller updated the composed
# resource, and the (plain K8s) Deployment controller did the rolling update.
# A chain of control loops — point this out explicitly.

# Also: image comes from spec.image (or the Composition default):
kubectl -n payments-team patch webapp payments --type merge \
  -p '{"spec":{"image":"ghcr.io/stefanprodan/podinfo:6.7.0"}}'
```

**Consume it** (prove the environment actually works):

```bash
kubectl -n payments-team port-forward service/webapp 9898:9898 &
PF_PID=$!
sleep 2; curl -s localhost:9898/ | head -1
kill $PF_PID
```

**Delete — and the platform cleans up:**

```bash
kubectl -n payments-team delete webapp payments
kubectl -n payments-team get all,cm      # composed resources cascaded away
# (the platform-owned namespace stays; remove it with 00-team-namespace.yaml)
```

> **On camera:** "A handful of lines created three resources; one delete
> removed them. Now imagine `kind: Database` or `kind: Bucket` behind the same
> pattern — that's a platform."

## 17. Crossplane vs Terraform — the Full Comparison

*(Verdict segment. Table on screen; full narration in narration.md Phase 9.)*

| | Terraform | Crossplane |
|---|---|---|
| **Model** | CLI pipeline: plan → apply → exit | Control plane: controllers reconcile forever |
| **Source of truth** | state file (lock it, store it, back it up) | the API server (etcd) |
| **Drift** | detected at next plan (bolt on cron+CI) | corrected continuously (seconds–~1 min) |
| **Trigger** | human/CI runs a CLI | any apply to the API (kubectl, GitOps, UI) |
| **Language** | HCL | YAML + your OpenAPI schemas; `crossplane render` for plan |
| **Abstraction** | modules — files consumers call | XRD + Composition — APIs consumers create |
| **Credentials** | on the runner's machine/env | ProviderConfig resources, swappable, no copy on laptops |
| **Day-2 (update, scale, delete)** | rerun the pipeline | patch the resource |
| **Ecosystem** | 15+ yrs, a very large provider registry | younger; strong AWS/GCP/K8s; gaps elsewhere |
| **Weak spots** | state pain, drift blindness, HCL for consumers | v2 churn (Appendix A), patchy provider coverage, YAML verbosity at scale |

**The verdict (deliver honestly, both ways):**

- Choose **Terraform** when: one-shot/brownfield builds, org-wide HCL
  fluency, provider coverage you need doesn't exist for Crossplane.
- Choose **Crossplane** when: infra is a product for many teams, you want
  GitOps/kubectl as the only interface, continuous reconciliation matters,
  and you have a platform team to own the API.
- **They coexist beautifully:** Terraform builds the cluster (it built this
  lab's VMs — the callback), Crossplane runs what lives in and around it.
- **The litmus test:** "Who notices when someone changes infrastructure by
  hand at 2am?" If the answer is "the next time a human runs a pipeline" —
  you have a pipeline. If it's "a controller, within a minute" — you have
  a control plane.

## 18. Cleanup / Reset

Guided:

```bash
make cleanup-ep01          # episode workloads; Crossplane stays installed
make crossplane-uninstall  # removes Crossplane itself (lab untouched)
```

Manual (same as the script, in order):

```bash
kubectl delete -f episodes/01-getting-started/manifests/04-webapp.yaml --ignore-not-found
kubectl delete -f episodes/01-getting-started/manifests/01-managed-resources.yaml --ignore-not-found
kubectl delete -f episodes/01-getting-started/manifests/00-team-namespace.yaml --ignore-not-found
kubectl delete namespace demo-team-a --ignore-not-found

# XRD + Composition are the "platform" — normally you keep them installed.
# To remove them too:
kubectl delete -f episodes/01-getting-started/manifests/03-composition.yaml --ignore-not-found
kubectl delete -f episodes/01-getting-started/manifests/02-xrd.yaml --ignore-not-found

# Full Crossplane removal:
kubectl delete -f lab/providers/30-provider-config.yaml --ignore-not-found
kubectl delete -f lab/providers/00-provider.yaml --ignore-not-found
kubectl delete -f lab/providers/40-functions.yaml --ignore-not-found
kubectl delete -f lab/providers/20-rbac.yaml --ignore-not-found
kubectl delete -f lab/providers/10-runtime-config.yaml --ignore-not-found
helm uninstall crossplane -n crossplane-system
kubectl delete namespace crossplane-system --ignore-not-found
```

> **Careful with namespace deletes:** deleting `crossplane-system` before
> the providers/MRs are gone can leave finalizers hanging (see
> Troubleshooting). The order above avoids that.

## Troubleshooting

| Symptom | Diagnosis | Fix |
|---|---|---|
| Provider stuck `Healthy=False` | `kubectl describe provider provider-kubernetes` → events | usually image pull from xpkg.upbound.io; wait or fix node egress |
| `Object` stuck `Synced=False` | `kubectl describe object <name>` → conditions + events | ProviderConfig name wrong (must be `default`); RBAC missing (`20-rbac.yaml`); SA name mismatch (apply `10-runtime-config.yaml` first) |
| WebApp never becomes `Ready` | `crossplane beta trace webapp/payments -n payments-team` | which composed resource is unhealthy? `kubectl logs -n crossplane-system -l pkg.crossplane.io/function=function-auto-ready` |
| WebApp `Ready=False`, message `Unready resources: ...` but pods are fine | composed plain K8s objects have no Ready condition | add `readinessChecks` per resource in `03-composition.yaml` (already done in this repo) |
| Edit-revert demo never reverts | provider older than v1.2.0 (no server-side apply) | pin `provider-kubernetes:v1.2.0` in `00-provider.yaml` |
| Composition renders nothing | functions not Healthy: `kubectl get functions` | apply `lab/providers/40-functions.yaml`, wait for Health |
| `crossplane: command not found` | CLI missing | see Section 4 for the install script (demo.sh degrades, but trace/render need it) |
| Namespace delete hangs on finalizers | crossplane-system removed while MRs still existed | `kubectl patch <mr> -p '{"metadata":{"finalizers":[]}}' --type merge` (last resort) |
| Drift heal takes >2 min | `--poll=30s` not applied (check the provider pod args) | confirm `10-runtime-config.yaml` was applied before the Provider; force reconcile: `kubectl -n crossplane-system delete pod -l pkg.crossplane.io/provider=provider-kubernetes` |
| Old-tutorial manifests rejected (`claimNames`, cluster-scoped XRs, `mode: Resources`) | v1 syntax against v2 | see Appendix A — this series is v2-only |

## Appendix A — Crossplane v1 vs v2 (why old tutorials mislead)

Crossplane 2.0 (2025) restructured core concepts. If a blog post contradicts
this guide, check its date first.

| Concept | v1 (most tutorials) | v2 (this series) |
|---|---|---|
| Composite resource scope | cluster-scoped | **Namespaced** (or Cluster) — `scope: Namespaced` in the XRD |
| Claims | `claimNames` — the developer-facing copy of an XR | **removed** — namespaced XRs *are* the developer resource |
| Composing resources | any scope | namespaced XRs compose only namespaced resources in their own namespace |
| Composing any kind | Crossplane/provider MRs only | **any** Kubernetes resource (e.g. a plain Deployment) |
| Compositions | `mode: Resources` (built-in patching) + Pipeline | **Pipeline only** — patch logic lives in functions |

## Appendix B — Glossary

| Term | One-liner |
|---|---|
| Crossplane | an add-on control plane for infrastructure, built from K8s CRDs + controllers |
| Package | an OCI image carrying CRDs + controllers (Provider), logic (Function), or a bundle (Configuration) |
| Provider | package that adds managed-resource kinds for one remote API |
| ProviderConfig | resource holding *how to authenticate* to the remote API |
| Managed resource (MR) | your desired remote object, reconciled continuously |
| XRD | your API definition (group/kind/schema) → generates a CRD |
| XR / composite resource | an instance of your API (e.g. `kind: WebApp`) |
| Composition | the recipe mapping an XR to composed resources, as a function pipeline |
| Composition function | a container doing one pipeline step (render desired resources) |
| `crossplane beta trace` | CLI tree of an XR and everything composed beneath it |
| `crossplane beta render` | offline composition render — the plan equivalent |
| Drift | actual ≠ desired; pipelines detect it late, control planes fix it |
