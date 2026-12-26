# Day 11 · Kubernetes and EKS

[Previous day](DAY-10-ECS.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-12-MONITORING.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
I[Ingress] --> S[Service]
S --> E[EndpointSlices]
E --> A[Ready Pod A]
E --> B[Ready Pod B]
D[Deployment] --> R[ReplicaSet]
R --> A
R --> B
```

ECR stores container images. ECS uses task definitions and services. Fargate supplies managed compute. EKS runs a managed Kubernetes control plane. Learn Kubernetes Deployments, Services, probes, requests, limits and persistent storage locally before paying for a cluster.

Helm packages Kubernetes templates and values. Argo CD compares the declared Git state with cluster state and can reconcile differences. A platform team can provide tested defaults for resource limits, telemetry, identity and deployment checks.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Check the selected cluster

```bash
kubectl config current-context
kubectl cluster-info
```

Only continue on your intended local kind or minikube practice cluster. Do not create resources in an unknown context.

### 2. Create a unique isolated exercise

```bash
ns=study-$(date +%s)
kubectl create namespace "$ns" && kubectl -n "$ns" create deployment web --image=nginx:alpine --replicas=2
kubectl -n "$ns" expose deployment web --port=80 --target-port=80
kubectl -n "$ns" rollout status deployment/web --timeout=120s
```

Stop if the namespace creation failed. The cluster needs registry access. This exercise uses a public example image. Pin reviewed digests for production.

### 3. Check traffic eligibility and clean up

```bash
kubectl -n "$ns" get pods --show-labels
kubectl -n "$ns" get svc,endpointslices
kubectl -n "$ns" describe deployment web
echo "$ns"
```

Expect two ready Pod addresses. When finished, only if this run created that namespace and it contains solely this exercise, use `kubectl delete namespace "$ns"`.

## Production troubleshooting

**No ready endpoints** · Compare selectors and Pod labels, then readiness and target port. A running Pod can still be excluded from traffic.

**Pod cannot start** · Inspect events before restarting. Distinguish scheduling, image download and application termination using describe and previous container logs.

## Applied scenario

A Deployment manages desired replicas using ReplicaSets. Pods run containers. A Service selects matching Pods, and EndpointSlices represent destinations. EKS manages the Kubernetes control plane. Teams still own workload configuration, access and appropriate compute choices.

- [ ] **Practical task** • Use the local Kubernetes commands below after checking context. Compare one Pod's labels, its readiness and the matching Service selector. Draw the path from load balancer to Service to ready Pod.

```bash
kubectl config current-context
# Continue only on a local practice cluster
kubectl get deploy,pods,svc,endpointslices -n default
kubectl get pods -n default --show-labels
kubectl get events -n default --sort-by=.metadata.creationTimestamp
```

**Incident practice** • A Pod is Running but receives no requests. Check readiness, selector labels, EndpointSlices, targetPort and the actual listener. Review network policy and ingress controller status after confirming endpoints.

## 20 interview questions

1. **Pod versus container?** A Pod groups containers sharing a network namespace and potentially volumes.

2. **Why use a Deployment?** Maintain replicas and manage controlled rollouts.

3. **Readiness versus liveness?** Readiness governs traffic eligibility. Liveness can trigger a restart.

4. **Why use a startup probe?** Allow slow initialization before liveness and readiness checks take over.

5. **Requests versus limits?** Requests inform scheduling. CPU limits can throttle and memory limit breaches can cause OOM termination.

6. **What does Pending suggest?** Check scheduling events, resource requests, taints, storage and IP availability.

7. **ImagePullBackOff?** Inspect registry path, credentials and network reachability.

8. **CrashLoopBackOff?** Read previous logs and termination reason before changing probes.

9. **How should a Pod access S3?** Assign a scoped workload identity such as EKS Pod Identity or IRSA.

10. **Why monitor subnet headroom?** Common EKS VPC CNI setups consume VPC addresses for Pods and can exhaust subnet capacity.

11. **Why does a Service have no ready endpoints?** Check selector labels, readiness conditions, namespace and endpoint publication.

12. **What is a namespace?** A scope for many Kubernetes resources. Add RBAC and network controls for isolation.

13. **Deployment versus StatefulSet?** Use StatefulSet when stable identity, ordered changes or per-replica storage matter.

14. **What is a DaemonSet?** A controller that schedules a Pod on each eligible node.

15. **Why use a Job?** It runs work to completion instead of maintaining a continuously running service.

16. **What is a PVC?** A request for persistent storage, often provisioned through a StorageClass.

17. **What does HPA scale?** Replica count based on configured metrics. Node capacity is a separate concern.

18. **Why might a rollout stall?** Insufficient resources, failing probes, pull failures or scheduling constraints.

19. **What does a PDB control?** It limits certain voluntary disruptions. It cannot prevent all outages.

20. **How do you roll back safely?** Verify compatible data and configuration, restore the previous intended revision and monitor readiness.
