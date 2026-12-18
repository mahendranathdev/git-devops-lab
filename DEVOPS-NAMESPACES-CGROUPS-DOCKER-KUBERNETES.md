# Linux namespaces and cgroups, Docker and Kubernetes internals

## 01 / One process, two views
Imagine you are on call. Nginx reports PID 1, the host shows PID 18420, and CPU use is only 50% of one core. Can both PIDs be right? Can the application still be CPU constrained? The labs show how to prove both.

```mermaid
flowchart TD
  A["Linux kernel"] --> B["PID namespace"]
  A --> C["Resource cgroup"]
  B --> D["Host PID 18420"]
  B --> E["Container PID 1"]
  D --> F["Same Nginx process"]
  E --> F
  C --> G["Half a CPU budget"]
  G --> F
```

### How to use this guide
Read sections 02 to 04 for Linux isolation, 05 to 07 for Docker, and 08 to 11 for Kubernetes. Section 12 is an incident exercise. Sections 13 to 16 contain 20 interview answers. Finish with the checklist and references in section 17.

### Lab environment
Use a disposable Linux VM with Bash, sudo, util-linux, procps, iproute, curl, systemd and cgroup v2. Docker labs assume a local rootful Docker Engine on Linux. For Kubernetes use kubectl and a disposable cluster with working networking and image pulls. Keep each lab in the same shell. Run one block at a time and stop on errors.

### What to record
For each lab save the command, one observed value, your interpretation and one alternative explanation. Example PIDs, paths and counters vary. Use synthetic data and keep employer logs and credentials out of your portfolio.

## 02 / Eight Linux namespaces
A namespace gives a group of processes its own view of a kernel resource. A child normally inherits its parent's namespaces. Linux can create new ones with clone or unshare, and a permitted process can join an existing one with setns.

### What each one separates
PID controls process numbers and visibility. An ancestor namespace can see descendants. A child cannot enumerate every host process. PID 1 has special signal and orphan-reaping responsibilities.

Mount gives processes a separate mount table. Changes can still propagate through shared mounts. The underlying files may be shared.

Network provides interfaces, routing tables, sockets and port spaces. Two independent network namespaces can each bind port 80.

UTS isolates the hostname and NIS domain name. It does not configure DNS. IPC isolates System V IPC objects and POSIX message queues.

User maps user and group IDs between namespaces. UID 0 inside can map to an unprivileged host ID. The mapping depends on runtime configuration.

Cgroup changes which part of the hierarchy a process sees as its root. The controllers enforce the actual budgets. Time can offset monotonic and boot-time clocks while leaving wall-clock time unchanged.

### Lab 1 / Inspect the current shell
```bash
lsns -p "$$"
ls -l /proc/$$/ns
readlink /proc/$$/ns/net
readlink /proc/1/ns/net
cat /proc/$$/uid_map
```

Compare links of the same type. Identical net identifiers mean the processes share a network namespace at that moment. Different identifiers say nothing about whether routing allows them to communicate. Permission errors can reflect restricted /proc access.

## 03 / Create isolation by hand
### Lab 2 / Change a hostname for one command
```bash
hostname
readlink /proc/$$/ns/uts
sudo unshare --uts bash -c '
  hostname devops-lab
  hostname
  readlink /proc/$$/ns/uts
'
hostname
```

Expect devops-lab only inside the child. The outer name should be unchanged. The quoted command runs only if unshare succeeds. Never run the inner hostname change separately on your host.

### Lab 3 / See PID 1 and a private process list
```bash
sudo unshare --pid --fork --mount-proc bash -c '
  echo "Shell PID = $$"
  ps -eo pid,ppid,comm
  echo "End of child shell"
'
```

The new PID namespace applies to children. The fork starts Bash there. Mounting a fresh proc filesystem makes ps reflect that namespace. Expect a small list including Bash as PID 1. The temporary namespaces disappear once no processes or references retain them.

### Lab 4 / Inspect an isolated network
```bash
ip -br addr
sudo unshare --net bash -c '
  ip -br link
  ip route
'
```

A fresh network namespace normally has only loopback, initially down, with no default route. It needs a configured connection such as a virtual Ethernet pair to reach another network. If unshare reports Operation not permitted, use a full lab VM where you have the required privileges. Keep production restrictions in place.

## 04 / Read cgroup v2 budgets
A cgroup is a hierarchy of processes used for accounting and resource control. A child remains subject to parent constraints. A local value of max can still sit under a finite parent budget.

```mermaid
flowchart TD
  A["Root hierarchy"] --> B["System services"]
  A --> C["User sessions"]
  B --> D["Lab service"]
  B --> E["Other services"]
  D --> F["CPU quota"]
  D --> G["Memory ceiling"]
```

### Lab 5 / Create a temporary systemd service
```bash
stat -fc %T /sys/fs/cgroup
cat /sys/fs/cgroup/cgroup.controllers
sudo systemd-run --unit=budget-lab --collect \
  -p CPUQuota=50% -p MemoryMax=256M -p TasksMax=64 sleep 180
cg=$(systemctl show budget-lab.service -p ControlGroup --value)
printf '%s\n' "$cg"
```

Continue within three minutes if the filesystem is cgroup2fs and cg is a nonempty service path. If the unit name was already in use, stop here and leave the existing unit alone.

```bash
base="/sys/fs/cgroup${cg:?missing service path}"
cd "$base" && cat cpu.max memory.max memory.current pids.max
cat "$base/cpu.stat" "$base/memory.events"
cd ~
sudo systemctl stop budget-lab.service
```

A cpu.max of 50000 100000 allows 50 ms of aggregate CPU time per 100 ms period. MemoryMax here is 268435456 bytes. A sleeping process uses very little of either budget. The unit expires automatically.

## 05 / Inside Docker Engine
### What happens during docker run
```mermaid
flowchart TD
  A["Docker CLI"] --> B["Engine API and dockerd"]
  B --> C["Image store or registry"]
  B --> D["Network and mounts"]
  B --> E["containerd"]
  E --> F["Runtime shim"]
  F --> G["runc"]
  G --> H["Container process"]
  F --> H
```

The CLI selects a Docker context and sends an API request. The daemon resolves the image, pulling missing layers as needed. A tag can move. A digest identifies specific content. Record the actual digest for a repeatable deployment.

Docker assembles a root filesystem, mounts and network configuration. In a typical Linux setup, containerd handles task lifecycle. A shim invokes an OCI runtime such as runc to create and start the process using a specification for namespaces, resources, mounts and permissions.

The shim stays available for lifecycle and exit reporting. The runc command usually finishes after startup. A missing runc process in ps is normal. Exact runtime and storage implementations vary.

### Image versus running container
Image layers supply a read-only starting point. With OverlayFS, lower directories supply original files and an upper directory records changes. Modifying a lower file may copy it up. Removing a lower file creates a marker that hides it. A writable layer survives a stop and start of the same container, but is discarded on removal. Use a named volume for data that must outlive it.

## 06 / Trace a running web server
### Lab 6 / Confirm the host and launch Nginx
```bash
docker context show
docker version
docker info | grep -Ei 'storage driver|cgroup|runtime'
docker run -d --name web-lab --memory=256m --cpus=0.5 \
  --pids-limit=100 -p 127.0.0.1:18080:80 nginx:alpine
docker image inspect nginx:alpine --format '{{json .RepoDigests}}'
curl -fsSI http://127.0.0.1:18080/
```

Use a free name and port. Continue only if creation succeeded. The host listens on loopback port 18080 for container port 80. Expect HTTP 200 after startup. If it fails, check docker logs web-lab and docker port web-lab.

### Compare the host and container views
```bash
pid=$(docker inspect -f '{{.State.Pid}}' web-lab)
echo "$pid"
ps -p "$pid" -o pid,ppid,comm
sudo grep '^NSpid:' "/proc/$pid/status"
docker exec web-lab cat /proc/1/comm
sudo ls -l "/proc/$pid/ns"
sudo nsenter -t "$pid" -n ip -br addr
docker top web-lab
```

A running container should give a positive host PID. NSpid may show the host ID followed by 1. The final ID is the innermost PID. In this lab the main program should be nginx. With nsenter, the host ip command observes the target network namespace.

### Why host inspection sometimes fails
A remote Docker context or Docker Desktop VM can return a PID that belongs to another machine. Run these host-side inspections on the Linux Engine host. Refresh the PID after any container restart.

## 07 / Diagnose container constraints
### Lab 7 / Find the kernel counters
Keep web-lab running. Read the unified hierarchy path from the host. Do not assume a fixed docker directory because systemd and cgroupfs paths differ.

```bash
docker stats --no-stream web-lab
rel=$(sudo awk -F: '$1=="0" {print $3}' "/proc/$pid/cgroup")
echo "$rel"
```

Check that rel refers to a dedicated container group, not the root. Then sample the counters twice.

```bash
dir="/sys/fs/cgroup${rel:?missing cgroup}"
for sample in 1 2; do
  cat "$dir"/{cpu.max,cpu.stat,memory.current,memory.max}
  cat "$dir"/{memory.events,pids.current,pids.max,io.stat}
  sleep 5
done
```

### Interpret the evidence
CPU quota divided by period should be 0.5. Rising nr_throttled means the group hit its CPU budget during more periods. Compare the change with nr_periods and request latency. An idle Nginx may show no increase.

memory.current includes charged memory such as cache. memory.high can cause reclaim pressure. memory.max sets a hard boundary. In memory.events, compare high, max, oom and oom_kill over time. A max event alone does not prove a kill.

pids.current counts tasks, including threads. At pids.max, creating another task can fail. io.stat reports device-level activity, including rbytes and wbytes where supported. Use deltas to estimate throughput.

### Finish the Docker lab
```bash
docker logs --tail 10 web-lab
docker stop web-lab
docker rm web-lab
```

## 08 / Kubernetes control loops
### Follow a Deployment from YAML to a running Pod
```mermaid
flowchart TD
  A["kubectl"] --> B["API server"]
  B --> C["etcd"]
  D["Controllers"] --> B
  E["Scheduler"] --> B
  B --> F["Node kubelet"]
  F --> G["CRI runtime"]
  G --> H["Pod sandbox and CNI"]
  G --> I["Containers"]
```

1. kubectl sends the desired object to the API server. Authentication, authorization, admission and validation govern the request. The API server persists accepted cluster state in etcd.

2. Controllers watch the API. A Deployment controller manages ReplicaSets. A ReplicaSet controller creates enough Pods to match the desired replica count. Each controller keeps comparing observed state with the target.

3. The scheduler filters unsuitable nodes, scores candidates and records a binding for each unscheduled Pod. Resource requests, placement rules and taints can affect the decision.

4. The assigned node's kubelet watches the API and asks a runtime such as containerd through the Container Runtime Interface (CRI) to prepare the Pod sandbox, obtain images and start containers. The runtime typically uses CNI plugins to set up networking.

5. The kubelet reports status and performs configured health checks. Readiness influences traffic. Failed liveness checks can trigger a restart. A startup probe delays the other two checks until it succeeds.

## 09 / How traffic reaches a Pod
A Kubernetes namespace groups API resources such as Deployments and Services. A Linux network namespace provides a network stack. Two Pods in the same Kubernetes namespace normally have separate network stacks.

```mermaid
flowchart TD
  A["Client Pod"] --> B["Cluster DNS lookup"]
  A --> C["Service IP and port"]
  D["EndpointSlices"] --> E["Service routing rules"]
  E --> C
  C --> F["Ready Pod A"]
  C --> G["Ready Pod B"]
```

### Follow one HTTP request
For a normal ClusterIP Service, cluster DNS resolves the Service name to a virtual IP. The Service selector matches Pod labels. EndpointSlices describe backend addresses and readiness. A data plane such as kube-proxy or an eBPF implementation uses this information to direct traffic to eligible endpoints. DNS resolves names and does not forward HTTP.

### What containers share
Containers in the same ordinary Pod share its network namespace and can communicate over localhost. Two processes cannot normally bind the same address and TCP port simultaneously. Containers have separate root filesystems. Mount a common volume to share files. Process namespaces are separate by default.

### Storage and resources
A PVC requests persistent storage. A PV represents storage backing the claim. CSI drivers integrate storage providers for operations such as provisioning and mounting. An emptyDir survives a container restart but is tied to the Pod's lifetime.

A CPU request of 100m means one tenth of a CPU for scheduling. A 500m limit normally sets a half-CPU time budget. A 128Mi memory limit is 134217728 bytes. Exceeding a memory request alone does not trigger a kill.

## 10 / Deploy a two-replica service
### Lab 8 / Check the target before creating anything
```bash
kubectl config current-context
kubectl get nodes
kubectl auth can-i create namespaces
```

Proceed only on your disposable lab cluster. Use an unused namespace. If creation fails, stop. Keep the same terminal for the remaining steps.

```bash
ns="internals-$RANDOM"
kubectl create namespace "$ns"
echo "$ns"
```

### Apply a Deployment with resource budgets and readiness
```bash
kubectl -n "$ns" apply -f - <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 2
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
        - name: nginx
          image: nginx:alpine
          ports:
            - containerPort: 80
          readinessProbe:
            httpGet: {path: /, port: 80}
            periodSeconds: 5
          resources:
            requests: {cpu: 100m, memory: 64Mi}
            limits: {cpu: 500m, memory: 128Mi}
YAML
kubectl -n "$ns" rollout status deploy/web --timeout=120s
kubectl -n "$ns" expose deploy web --port=80 --target-port=80
kubectl -n "$ns" get deploy,rs,pods,svc -o wide
```

Expect two ready replicas and a ClusterIP. The selectors must match the template labels. The two containers together request 200m CPU and 128Mi memory. Cluster policies can reject this simple lab image. Inspect the rejection before changing anything.

## 11 / Verify, replace and roll back
### Lab 9 / Check routing from a client inside the cluster
```bash
kubectl -n "$ns" get endpointslices \
  -l kubernetes.io/service-name=web -o wide
kubectl -n "$ns" run client --image=busybox:1.36 \
  --restart=Never --rm -i -- wget -qO- http://web
```

Expect the Nginx welcome page. If it fails, check the client image pull, Service DNS, ready endpoints, target port and NetworkPolicies. A port-forward alone would bypass the normal Service routing path.

### Lab 10 / Observe reconciliation
```bash
kubectl -n "$ns" get pods -o wide
pod=$(kubectl -n "$ns" get pod -l app=web \
  -o jsonpath='{.items[0].metadata.name}')
kubectl -n "${ns:?}" delete pod "${pod:?}"
kubectl -n "$ns" get pods -w
```

Press Ctrl+C after two Pods are ready. Compare names with the earlier output. The ReplicaSet restores its desired count by creating a new Pod. Restarting a container inside a Pod would retain the Pod UID.

### Lab 11 / Roll out a change and undo it
```bash
kubectl -n "$ns" set env deploy/web LAB_REVISION=two
kubectl -n "$ns" rollout status deploy/web --timeout=120s
kubectl -n "$ns" rollout history deploy/web
kubectl -n "$ns" get rs
kubectl -n "$ns" rollout undo deploy/web
kubectl -n "$ns" rollout status deploy/web --timeout=120s
```

Changing the Pod template produces a new revision. Undo restores a prior template if retained. It does not undo database migrations, volume writes or external configuration changes. Keep the lab for section 12.

## 12 / Incident drill and cleanup
### Scenario / The dashboard is green but requests are slow
Suppose the host has eight CPUs and an API container has a half-CPU limit. It uses 0.49 CPU. Over 60 seconds nr_periods increases by 600 and nr_throttled by 420. That is 70% of measured periods with throttling. It does not mean 70% CPU utilization or 70% of requests failed.

Compare latency, traffic and throttled periods over the same interval. Check downstream dependencies and recent changes. Reproduce under controlled load, change one variable, then compare throughput and p95 latency. Confirm node capacity before increasing limits.

### Collect Kubernetes evidence
```bash
kubectl -n "$ns" get pods -o wide
kubectl -n "$ns" describe pods -l app=web
kubectl -n "$ns" logs -l app=web --tail=20 --prefix
kubectl -n "$ns" get events --sort-by=.metadata.creationTimestamp
```

For Pending, look for FailedScheduling, CPU requests or unbound claims. For ImagePullBackOff, check the exact image reference, registry connectivity and pull credentials. For CrashLoopBackOff, inspect the previous termination and logs before restarting.

```bash
pod=$(kubectl -n "$ns" get pod -l app=web \
  -o jsonpath='{.items[0].metadata.name}')
kubectl -n "$ns" logs "$pod" -c nginx --previous
```

A healthy new Pod can have no previous logs. Exit 137 suggests SIGKILL. Check OOMKilled, memory events and node pressure before attributing the failure to memory.

### Remove only the namespace you created
```bash
kubectl config current-context
kubectl -n "${ns:?}" get all
```

Confirm the same cluster and your disposable namespace. This deletes everything inside that namespace, including resources omitted by get all.

```bash
kubectl delete namespace "${ns:?}"
```

## 13 / Interview practice: Linux isolation
### 01. How can two containers both have PID 1?
Each can have a separate PID namespace. The host sees distinct PIDs. I find the host PID with docker inspect and compare the NSpid field in /proc/PID/status with the container view. PID 1 also needs to handle shutdown signals and reap orphaned children.

### 02. How do namespaces and cgroups work together?
Namespaces give processes separate views of resources. Cgroups account for resource use and enforce budgets. For example, Nginx can have its own interfaces and port 80 while a cgroup limits it to half a CPU.

### 03. Why can ps show host processes after unshare?
A PID namespace applies to new children, and ps reads the mounted proc filesystem. I use unshare with --pid, --fork and --mount-proc so the child and its process listing agree.

### 04. Does root inside a container equal root on the host?
The answer depends on UID mapping and privilege configuration. With user namespace remapping, container root can map to a different host ID. Without remapping the numeric UID may match. Capabilities, seccomp, SELinux and mounts still affect access. I inspect uid_map and avoid unnecessary privileges.

### 05. Can two containers listen on port 80?
Yes, in separate network namespaces. They need different host ports to publish on the same host IP and protocol. Two containers in one normal Pod share a network stack, so binding the same address and port usually conflicts.

## 14 / Interview practice: Performance
### 06. What does cpu.max of 50000 100000 mean?
The group can use 50000 microseconds of aggregate CPU time each 100000 microseconds. Two busy threads on two CPUs can exhaust it in about 25 ms of wall time. The quota does not pin them to a particular core.

### 07. Why is my service slow when the node is idle?
The container or its parent group may have exhausted its quota. I compare cpu.stat deltas with latency and inspect upstream and downstream waits. I would test a measured quota change in staging before changing production.

### 08. How do memory.high and memory.max differ?
Crossing high can make processes spend time reclaiming memory. Max is a hard limit. If reclaim cannot bring usage under control, an OOM kill can occur. I check memory.current and changes in memory.events alongside application memory metrics.

### 09. Why might a service fail to create threads with free RAM?
A task limit can include threads. I compare pids.current with pids.max, inspect pids.events and parent limits, then check process limits and whether a thread pool is growing without bounds.

### 10. Does exit code 137 prove an OOM kill?
No. It commonly indicates SIGKILL, which can also occur after a shutdown timeout or manual termination. I compare last termination reason, cgroup events and node logs at the time of the incident.

## 15 / Interview practice: Docker
### 11. What happens after docker run?
The CLI contacts the selected Engine. The daemon resolves the image, prepares mounts and networking, then delegates lifecycle work to containerd in a typical installation. A shim invokes an OCI runtime such as runc, which starts the isolated process.

### 12. Why do I see a shim but no runc in ps?
The runtime can exit after creating and starting a container. A shim continues handling tasks such as exit reporting and standard streams. I use docker inspect and docker top to check the workload itself.

### 13. What happens to data after container removal?
Changes in the container's writable layer are lost. A separately managed named volume normally remains. I verify the mount destination with docker inspect and test restoring a backup before relying on persistent storage.

### 14. Why does curl work inside the container but fail outside?
I check the application bind address first. A listener on container loopback alone may be unreachable through port publishing. I check docker port, host address, protocol, firewall policy and logs. EXPOSE alone does not publish a port.

### 15. How is a container different from a VM?
An ordinary Linux container shares its host kernel and runs isolated processes. A VM runs its own guest kernel on virtual hardware. Containers often start faster. The shared kernel affects isolation decisions, especially for untrusted workloads.

## 16 / Interview practice: Kubernetes
### 16. Who creates the Pod and who starts its containers?
For a Deployment, controllers create a ReplicaSet and then Pod objects through the API. The scheduler chooses a node. Its kubelet works through CRI with a runtime to prepare the sandbox and start containers. The scheduler does not launch processes.

### 17. Why can a Pod remain Pending despite low CPU usage?
Scheduling considers requests against allocatable capacity and other constraints. Live CPU utilization alone is insufficient. I read describe pod events and check taints, affinity, volume binding and requests already committed on each node.

### 18. How do readiness, liveness and startup probes differ?
Readiness governs eligibility for ordinary Service traffic. Repeated liveness failure can restart a container. Startup protects slow initialization by delaying liveness and readiness until startup succeeds. A temporary database outage should rarely cause every replica to restart.

### 19. The Service exists but has no usable endpoints. What next?
I compare the selector with Pod labels and check EndpointSlice addresses and ready conditions. Then I verify the readiness probe and targetPort. If endpoints look healthy, I test DNS, direct Pod access and Service access from a permitted client.

### 20. Can Kubernetes run a Docker-built image without Docker Engine?
Yes. A CRI runtime such as containerd or CRI-O can pull a compatible image from a registry. I check CPU architecture, OS, tag or digest and registry access. CNI handles network setup and CSI integrates storage. These are separate concerns from building an image.

## 17 / Review and further reading
### Three sessions for a working week
Session 1, 35 minutes. Complete labs 1 to 5. Explain why changing the child hostname left the parent unchanged. Calculate the CPU allowance without looking at the answer.

Session 2, 35 minutes. Complete labs 6 and 7. Record the image digest, two PID views, actual cgroup path and one counter delta. Clean up the container.

Session 3, 50 minutes. Complete labs 8 to 11 and the incident drill. Save the before and after Pod names, EndpointSlices and rollout history. Remove the practice namespace.

### Your 60-second interview answer
Start with a symptom. Explain the mechanism, name the evidence and describe how you would verify recovery. For example, describe a lab service that responded slowly despite low host utilization. Explain how you would test for throttling and compare latency before and after a controlled change. Clearly distinguish a lab exercise from a production incident.

### Technical references
[Linux manual | Namespace types and APIs](https://man7.org/linux/man-pages/man7/namespaces.7.html)

[Linux kernel | Cgroup v2 interfaces](https://docs.kernel.org/admin-guide/cgroup-v2.html)

[Docker | Container fundamentals](https://docs.docker.com/get-started/docker-overview/)

[Kubernetes | Cluster architecture](https://kubernetes.io/docs/concepts/architecture/)

[Kubernetes | Requests and limits](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)

[containerd | Runtime v2 and shims](https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md)

[Kubernetes | Deployments and rollback](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)

[Kubernetes | Services and endpoints](https://kubernetes.io/docs/concepts/services-networking/service/)

[Docker | Resource constraints](https://docs.docker.com/engine/containers/resource_constraints/)
