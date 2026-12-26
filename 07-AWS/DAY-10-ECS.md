# Day 10 · CI/CD, ECR and ECS

[Previous day](DAY-09-JENKINS.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-11-KUBERNETES.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
B[Trusted build] --> E[ECR digest]
E --> R[Task revision]
R --> T[ECS tasks]
T --> H{Ready?}
H -->|No| P[Restore prior revision]
H -->|Yes| L[Serve traffic]
```

ECR stores container images. ECS uses task definitions and services. Fargate supplies managed compute. EKS runs a managed Kubernetes control plane. Learn Kubernetes Deployments, Services, probes, requests, limits and persistent storage locally before paying for a cluster.

CI runs tests and builds an artifact. Delivery promotes a tested artifact through environments. Jenkins and GitHub Actions orchestrate jobs. CodePipeline can coordinate stages, CodeBuild can build and test, and CodeDeploy supports deployment strategies for supported targets. Use temporary cloud credentials and separate trusted deployment jobs from untrusted pull requests.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Identify the deployed image locally

```bash
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
docker image ls
```

Pick an existing lab image. Check the running container and tag before looking at repository digests.

### 2. Read the local manifest information

```bash
image=issue-api-lab:local
docker image inspect "$image" --format '{{.Architecture}} {{.Id}} {{json .RepoDigests}}'
```

Replace the image with your own if necessary. A local image ID is not proof of the pushed registry digest.

### 3. Compare with a real sandbox if available

```bash
aws --profile lab-readonly --region ap-south-1 sts get-caller-identity
aws --profile lab-readonly --region ap-south-1 ecs list-clusters
aws --profile lab-readonly --region ap-south-1 ecr describe-repositories --query 'repositories[].repositoryName'
```

Optional real AWS reads. Skip if using only Floci. Use a verified sandbox identity. Empty results can mean the wrong Region.

## Production troubleshooting

**CannotPullContainerError** · Read the stopped task reason. Check image existence, platform, execution role, ECR reachability and access to S3 image layers.

**Container starts but cannot read S3** · Inspect the application task role, exact key, endpoint policy and KMS permissions. Changing the execution role alone will not grant runtime SDK permissions.

## Applied scenario

Push a tested image to ECR. Register an ECS task definition revision and update the service with a reviewed deployment strategy. Fargate runs tasks without managing EC2 worker hosts. Keep execution and application permissions separate.

- [ ] **Practical task** • Run `docker ps`, `docker image ls` and `docker stats --no-stream` locally. For an existing image run `docker image inspect IMAGE_NAME --format '{{json .RepoDigests}}'`. A local build may have no registry digest. Write the release checks from the diagram below.

```mermaid
flowchart TD
  G[Reviewed commit] --> T[Tests and scan]
  T --> P[Push ECR image]
  P --> S[Deploy digest to staging]
  S --> C{Business check passes?}
  C -->|No| F[Stop]
  C -->|Yes| A[Approved ECS rollout]
  A --> M{Healthy?}
  M -->|No| R[Revert revision]
  M -->|Yes| D[Complete]
```

**Incident practice** • An ECS deployment stalls. Inspect service events and stopped reasons. Separate pull or secret retrieval errors from a running app that fails ALB checks. Roll back a faulty revision only when compatible with current data.

## 20 interview questions

1. **Tag versus digest?** A tag can move. A digest identifies specific content.

2. **Why build once?** Staging and production should test and run the same artifact.

3. **What is a task definition?** A versioned description of containers, resources, networking and roles.

4. **Task versus service?** A task is a running instantiation. A service maintains desired tasks.

5. **Which role pulls a Fargate image?** The execution role. Applications call AWS with the task role.

6. **How does private ECR access work?** Provide appropriate NAT or endpoints for ECR and S3 layers, plus required permissions.

7. **Why is a container unreachable?** Check binding address, container port, target group port and task security group.

8. **Rolling versus blue-green?** Rolling replaces batches. Blue-green shifts traffic between separate environments.

9. **What should block promotion?** Failed tests, policy violations, unhealthy targets or business regression.

10. **How do you recover?** Restore a known good compatible task definition and verify customer-facing behavior.

11. **What is ECR?** A container registry that stores image manifests and layers with repository access controls.

12. **Why can image architecture matter?** A binary built only for ARM can fail on an x86 worker. Check the manifest.

13. **How does a canary reduce risk?** Expose a small population first and compare failure rates with a baseline.

14. **How does task networking affect security?** With awsvpc, tasks have ENIs and security groups controlling their connections.

15. **Which ALB target type suits awsvpc tasks?** Use IP targets because registration uses task IP addresses.

16. **Why use separate build and release identities?** Building code does not require authority to change production.

17. **What happens when an essential container exits?** The task stops and the service may launch a replacement to maintain capacity.

18. **What is a deployment circuit breaker?** For supported ECS rolling deployments it detects failed launches or health progression and can trigger rollback.

19. **How do you rotate injected secrets?** Refresh tasks safely when values are loaded at startup and verify the new sessions.

20. **How do you handle incompatible schema changes?** Expand the schema compatibly, migrate data, switch applications and remove old fields later.
