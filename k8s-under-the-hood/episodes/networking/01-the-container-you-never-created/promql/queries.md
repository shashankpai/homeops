# Networking Part 01 — PromQL Queries: The Container You Never Created

Against the lab's Prometheus (http://192.168.1.81:30900, any node IP).
**Metric and label names are confirmed on the lab before recording**; the
alternatives are noted where K3s/kubelet versions differ.

---

## Sandboxes vs containers

### 1. Pods (sandboxes) the kubelet is running, per node

```promql
kubelet_running_pods
```

One per Pod on the node, which means one per **sandbox**. This is the number
that matches `crictl pods` (P1).

### 2. App containers running, per node

```promql
kubelet_running_containers{container_state="running"}
```

The app containers. It should exceed the Pod count (Pods with several
containers), but the **pause containers are not in it**: the gap between
"containers I wrote" and "processes on the node" is exactly what the
episode is about. *(confirm the label name on this kubelet version)*

## The pause overhead

### 3. Pod-level memory (includes pause)

```promql
sum by (pod) (container_memory_working_set_bytes{namespace="pause-lab", container=""})
```

cAdvisor reports a series for the **Pod's cgroup** with an empty `container`
label. It covers everything in the Pod, pause included.

### 4. App-container memory (excludes pause)

```promql
sum by (pod) (container_memory_working_set_bytes{namespace="pause-lab", container!="", container!="POD"})
```

The containers you wrote. (`container="POD"` is the older label for the
sandbox's own series; excluded here, which is why the lab's `MemoryNearLimit`
alert excludes it too.) *(confirm which label K3s emits)*

### 5. The difference: the shared overhead per Pod

```promql
sum by (pod) (container_memory_working_set_bytes{namespace="pause-lab", container=""})
  - sum by (pod) (container_memory_working_set_bytes{namespace="pause-lab", container!="", container!="POD"})
```

Small, but paid once per Pod. Includes pause and any other Pod-level memory.

## The Pod IP and the restarts (Experiment A vs B)

### 6. The Pod's IP over time

```promql
kube_pod_info{namespace="pause-lab", pod="hidden"}
```

Legend `{{pod}} {{pod_ip}}`. The `pod_ip` label **changes** when the sandbox is
rebuilt (Experiment B), producing a new series. It does not change when only
the app container restarts (Experiment A).

### 7. App container restarts

```promql
kube_pod_container_status_restarts_total{namespace="pause-lab"}
```

Steps up after Experiment A. After Experiment B, what it shows for the
recreated containers depends on the kubelet version *(confirm)*.

## Panel-to-story mapping (dashboard uid `net01-pause`)

| Query | Phase | Story beat |
|---|---|---|
| 1, 2 | 2, 7 | sandboxes vs containers per node |
| 3, 4, 5 | 7 | the pause overhead, as a difference |
| 6 | 6 | the IP changing only when the sandbox is rebuilt |
| 7 | 6 | restarts: Experiment A's evidence |
