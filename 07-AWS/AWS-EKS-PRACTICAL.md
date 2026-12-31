# 8 · EKS and Kubernetes

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Roll out two replicas and recover from a broken readiness probe. Start with a local kind cluster on your 8 GB laptop. Run one cluster at a time.

```mermaid
flowchart TD
 D[Deployment] --> R[ReplicaSet]
 R --> A[Pod A]
 R --> B[Pod B]
 S[ClusterIP service] --> A
 S --> B
```

## Local practical

Prerequisites: Docker, kind and kubectl. Use a fresh named cluster. Stop if the name already exists or creation fails. Every write targets the explicit local context.

```bash
kind create cluster --name aws-practice
kubectl --context kind-aws-practice get nodes
kubectl --context kind-aws-practice create namespace web-lab
```

Save as web.yaml. A ClusterIP avoids provisioning an external AWS load balancer.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 2
  strategy:
    rollingUpdate:
      maxUnavailable: 0
      maxSurge: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
        - name: nginx
          image: nginx:stable-alpine
          ports:
            - containerPort: 80
          readinessProbe:
            httpGet: {path: /, port: 80}
            periodSeconds: 5
          resources:
            requests: {cpu: 25m, memory: 32Mi}
            limits: {cpu: 200m, memory: 128Mi}
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  type: ClusterIP
  selector: {app: web}
  ports:
    - port: 80
      targetPort: 80
```

```bash
labkubectl() { kubectl --context kind-aws-practice -n web-lab "$@"; }
labkubectl apply -f web.yaml
labkubectl rollout status deployment/web --timeout=180s
labkubectl get pods,svc,endpointslices
labkubectl port-forward svc/web 18080:80
```

From another terminal run `curl -fsSI http://127.0.0.1:18080/`. Expect HTTP 200. Stop forwarding with Ctrl+C. The tunnel tests one selected pod. Check EndpointSlices for two ready addresses.

## Break and recover locally

```bash
labkubectl patch deployment web --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/missing-lab-page"}]'
labkubectl rollout status deployment/web --timeout=40s
labkubectl get pods
labkubectl get events --sort-by=.metadata.creationTimestamp | tail
labkubectl rollout undo deployment/web
labkubectl rollout status deployment/web --timeout=180s
```

The first rollout should time out with a new unready pod. Look for HTTP 404. Old ready pods remain because maxUnavailable is zero. A scheduling error instead means there may be insufficient capacity for the extra pod. After undo expect two ready replicas. Delete only this local lab with `kind delete cluster --name aws-practice`.

## EKS extension on an existing authorized sandbox

EKS control plane, nodes, storage, networking and observability can cost money. Avoid creating a cluster just for this exercise. Use AWS CLI v2, a compatible kubectl and a role with cluster access. With no sandbox, compare the local checks with this read-only workflow.

```bash
read -rp 'Approved EKS sandbox cluster: ' CLUSTER
CFG=$(mktemp)
aws eks update-kubeconfig --region ap-south-1 --name "$CLUSTER" --kubeconfig "$CFG" &&
  kubectl --kubeconfig "$CFG" config current-context &&
  kubectl --kubeconfig "$CFG" auth can-i get pods -n web-lab
```

If permitted, inspect `kubectl --kubeconfig "$CFG" -n web-lab get pods`. Remove the temporary local config with `rm -f -- "$CFG"`. A private endpoint requires a permitted network path. IAM identity, EKS access and Kubernetes authorization are separate checks. Do not use the local failure exercise on a shared cluster.

## Interview practice

1. **What is EKS?** Managed Kubernetes control plane on AWS.
2. **What is a pod?** A scheduling unit for containers.
3. **What is a node?** Compute that runs pods.
4. **What is a Deployment?** A controller for declarative rollouts.
5. **What is a ReplicaSet?** A controller maintaining pod count.
6. **What is a namespace?** A scope for namespaced resources.
7. **What is a selector?** A label match used to identify resources.
8. **What is ClusterIP?** A cluster-internal service address.
9. **What does readiness do?** Controls eligibility for normal service traffic.
10. **What does liveness do?** Can trigger container restart after failures.
11. **What is a request?** A resource amount used for scheduling.
12. **What is a limit?** An enforced resource ceiling.
13. **What is maxSurge?** Allowed extra rollout capacity.
14. **What does maxUnavailable zero mean?** Avoid planned reductions in available replicas.
15. **Why check EndpointSlices?** To verify selected backends and readiness.
16. **What does rollout undo restore?** A prior workload template.
17. **What is kubeconfig?** Client contexts, endpoints and authentication settings.
18. **What is RBAC?** Role-based Kubernetes access control.
19. **Why can a pod stay Pending?** Insufficient resources or incompatible placement constraints.
20. **Why use kind first?** To practice locally without EKS infrastructure charges.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/eks/latest/userguide/create-kubeconfig.html) · [AWS guide 2](https://docs.aws.amazon.com/eks/latest/userguide/sample-deployment.html)

[Lab 7](AWS-ECR-ECS-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 9](AWS-CLI-PRACTICAL.md)
