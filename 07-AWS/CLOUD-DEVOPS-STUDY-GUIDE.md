# Cloud skills for a DevOps role

**Study goal** • Take a Docker API from a Git commit to a reliable service. Explain how traffic reaches it, how it gets permission, what a failed release looks like and how you recover. Learn one cloud deeply first. This guide uses AWS.

[Foundations](AWS-FOUNDATIONS.md) · [Network design](AWS-ARCHITECTURE.md) · [Labs and interview answers](DEVOPS-WORKBOOK.md) · [Service lookup](AWS-SERVICES-REFERENCE.md) · [System designs](AWS-SYSTEM-DESIGN.md)

## What employers ask for

A small sample reviewed 26 December 2026. These are examples of role requirements, not a ranking of the whole job market.

- [Bosch AWS DevOps Support](https://jobs.smartrecruiters.com/BoschGroup/744000168222449) combines Git, Jenkins or GitHub Actions, AWS infrastructure, Kubernetes, monitoring and production troubleshooting. Practise explaining an incident from detection through verification.
- [Capgemini AWS DevOps Engineer, Bangalore](https://careers.capgemini.com/job/Bangalore-AWS-Devops-Engineer/1399296633/) includes AWS networking, compute, Terraform or CloudFormation, Docker and EKS. Practise reviewing an infrastructure change before deployment.
- The [AWS DevOps guide](https://docs.aws.amazon.com/aws-certification/latest/devops-engineer-professional-02/devops-engineer-professional-02.html), [Microsoft AZ-400 guide](https://learn.microsoft.com/en-us/certifications/resources/study-guides/az-400) and [Google Cloud DevOps guide](https://cloud.google.com/learn/certification/cloud-devops-engineer) give broader coverage of delivery, operations, security and reliability. Use these as topic checklists. No exam is required to start these labs.

## Priority 1 · Build a foundation

| Topic | What to understand | How to prove it |
|---|---|---|
| Cloud model | A Region contains Availability Zones. A subnet belongs to one AZ. A managed database shifts host maintenance to the provider while you still own access, data and recovery choices. | Draw what survives losing one AZ. Identify any single dependency that still fails. |
| IAM and accounts | Separate lab and production. A role trust policy identifies who may assume it. Permissions govern actions and resources. Explicit denies can override allows. Use MFA and short-lived access. | Explain why a valid caller can still receive S3 AccessDenied. Identify the caller, action, resource and policy conditions. |
| VPC and routing | Plan non-overlapping CIDRs. A public subnet routes to an internet gateway. Direct IPv4 internet access also needs a public address and permitted traffic. Private workloads can use NAT for outbound IPv4 or endpoints for supported services. | Trace a request and its reply. Check DNS, routes, stateful security groups and stateless network ACLs including return ports. |
| DNS, HTTPS and balancing | Route 53 resolves the name. An ALB can terminate TLS using an ACM certificate. Listener rules select target groups. Health checks determine which targets are ready. | Explain why a valid certificate can coexist with a failing API. Test hostname, path and target health separately. |
| Compute | EC2 gives OS control. Auto Scaling replaces instances using a launch template. ECS runs container tasks. Lambda runs event-driven code. | Choose a runtime for a long-running API and another for processing uploaded files. Explain runtime limits, scaling and maintenance. |
| Storage and databases | EBS is block storage for a VM, EFS is shared file storage, S3 stores objects. RDS handles relational workloads. DynamoDB suits known key-based access patterns. | Choose where to put a Linux filesystem, uploaded PDFs and transactional issue records. Restore a test file and compare its checksum. |
| Cost and cleanup | Check billing ownership, tags, retention and budgets before creating resources. NAT gateways, load balancers, public IPv4, snapshots and managed clusters can add cost. Budget alerts do not cap spend. | List what might still be billed after stopping a VM. Confirm cleanup by Region and review billing after usage is reported. |

## Priority 2 · Ship and operate one system

### Example design for an issue tracker

The diagram separates the release path from live traffic. The load balancer spans public subnets. Place tasks in private subnets and restrict database access to the application security group.

```mermaid
flowchart TD
  G[Git push] --> C[CI tests and image scan]
  C --> R[ECR image by digest]
  C --> D[Approved ECS deployment]
  R --> A[Task in AZ A]
  R --> B[Task in AZ B]
  D --> A
  D --> B
  U[HTTPS client] --> L[Application Load Balancer]
  L --> A
  L --> B
  A --> DB[Multi-AZ RDS]
  B --> DB
  A --> M[CloudWatch]
  B --> M
```

**Walk through it aloud.** The client resolves the API name and connects on 443. The ALB forwards to the container port, for example 8000. Each task connects to the database endpoint on the engine port. If one task fails, healthy targets can still serve requests if enough capacity remains. A new task also needs a working route to image layers, logs and any startup secrets. Check NAT or the required endpoints before blaming the app.

1. **Terraform and infrastructure as code.** Learn providers, variables, resources, outputs, modules and state. State maps resource addresses to actual objects and can contain secrets. Restrict remote state access, enable locking where supported and separate environments. Stop on an unexpected replacement. Compare the plan with the current resource and recent manual changes.
2. **CI/CD.** Pick GitHub Actions or Jenkins first. On a pull request run unit tests, lint and Terraform checks. On a trusted merge build once, scan, push to ECR and record the digest. Deploy that digest to staging, test a business request, approve promotion and verify production. For GitHub Actions use scoped OIDC trust to obtain temporary AWS credentials. Keep deploy permission away from untrusted pull requests.
3. **ECS before EKS.** A task definition describes containers and resources. A service maintains desired task count. Fargate supplies managed compute. The [execution role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs-iam-role-overview.html) supports startup actions such as pulling an image. The task role gives application code AWS permissions. If the app starts but cannot read S3, investigate the task role first.
4. **Kubernetes.** Practise locally with kind or minikube. A Deployment manages replicas and updates. A Service selects Pods. Readiness controls traffic eligibility, liveness can trigger restarts and startup probes protect slow startup. Learn requests, limits, autoscaling, persistent volumes, Helm and RBAC. Then study EKS networking, workload identity and node capacity.
5. **Observability.** Track request rate, errors, duration and saturation. Use CloudWatch metrics for trends, application logs for request details, traces for slow dependencies and CloudTrail for recorded API activity. Learn Prometheus queries and Grafana dashboards after you can explain which alert needs action.
6. **Reliability.** Define success from the user's perspective. A 99.9% request success objective allows 100 bad requests per 100,000 eligible requests. Define the measurement window and exclusions. An RPO of 15 minutes limits tolerable data loss. An RTO of one hour limits recovery time. Measure both in a restore drill. Replication alone can copy accidental deletion.
7. **Security and release safety.** Keep secrets out of Git, logs and images. Use Secrets Manager or Parameter Store with appropriate access and encryption. Rotate exposed credentials before cleaning history. Prefer backward-compatible database migrations so the previous app version can still read data after rollback.

## Two weeks of practice

Allow 30 to 60 minutes per session. Split longer exercises. Check a box only when you can demonstrate the result. Run from the repository root on a lab machine.

- [ ] **Day 1** · Draw the design from memory. Mark every public endpoint and every private dependency.
- [ ] **Day 2** · Read [AWS foundations](AWS-FOUNDATIONS.md) and inspect the [Floci script](floci-s3-lab.sh). Identify its endpoint and test credentials. Run only on your local emulator host. Record the object round trip.
- [ ] **Day 3** · Plan a VPC using 10.20.0.0/16. Allocate two public and two private /24 networks in two AZs. Write down which routes differ.
- [ ] **Day 4** · Complete the [Terraform exercise](network/main.tf) using workbook section 4. Explain what validation catches and what requires a real deployment.
- [ ] **Day 5** · Trace HTTPS to the API. Document DNS, certificate, listener, target port and database port. Predict the effect of a wrong health path.
- [ ] **Day 6** · Compare EC2, ECS and Lambda for the API. Write down the OS patching owner and scaling unit for each.
- [ ] **Day 7** · Run the local rollback drill below. Save the failing request and the successful recovery check.
- [ ] **Day 8** · Build the Docker API from workbook section 5. Record its image ID. Explain why a local image ID differs from a registry manifest digest.
- [ ] **Day 9** · Write a CI test job. Break one test on a practice branch and show that a failed check prevents release.
- [ ] **Day 10** · Sketch an ECS task definition. Separate task and execution permissions. Document how a private task pulls an image.
- [ ] **Day 11** · On a local Kubernetes cluster inspect a Deployment, its Pods and Service endpoints. Match the selectors to labels.
- [ ] **Day 12** · Define an error-rate alert with a minimum traffic threshold. Write the first three diagnostic checks.
- [ ] **Day 13** · Restore a sample backup in isolation. Compare checksums, time the restore and list ongoing costs.
- [ ] **Day 14** · Give a three-minute architecture walkthrough. Include one failure, one trade-off and evidence of recovery. Publish only sanitized lab evidence.

### Local commands and expected results

```bash
# Check your local lab before running the emulator exercise
docker ps --format 'table {{.Names}}\t{{.Ports}}'
cat 07-AWS/floci-s3-lab.sh
# On the configured Floci host only
bash 07-AWS/floci-s3-lab.sh
```

Floci lets you rehearse API calls. A simulated success cannot establish real IAM enforcement, network reachability, failover or billing.

```bash
# Local incident simulation using Python 3
python3 07-AWS/cloud-drill.py

# Local Terraform checks with Terraform installed
terraform -chdir=07-AWS/network fmt -check
terraform -chdir=07-AWS/network init -backend=false
terraform -chdir=07-AWS/network validate
```

Expect the simulated homepage to stay healthy while an issue request fails with 503. Recovery must restore the expected record. Terraform formatting checks style, initialization prepares dependencies and validation checks configuration consistency. None of these commands deploys the design.

```bash
# Confirm this is your local cluster before inspecting workloads
kubectl config current-context
kubectl get deploy,pods,svc,endpointslices -n default
kubectl get events -n default --sort-by=.metadata.creationTimestamp
```

An empty namespace may be correct. Confirm context and namespace before diagnosing a missing workload.

## Interview drills

| Scenario | A strong first answer |
|---|---|
| Homepage works, issue lookup fails | Reproduce with a synthetic record. Compare response content, error rate and release timestamp. Trace the database call. Roll back a bad release if schema compatibility permits and verify the same record. |
| Private task cannot pull its image | Read the stopped task reason. Separate a registry denial from DNS or connection timeout. Check image digest, execution role, routes and ECR and S3 reachability. |
| Application receives S3 403 | Identify the runtime role and exact object key. Check object permissions, bucket policy, organization restrictions, endpoint policy and KMS permissions if relevant. Avoid granting broad admin access. |
| Latency rises while CPU stays low | Compare p95 duration across dependencies. Check connection pool waits, database locks, DNS and downstream timeouts before adding CPU. |
| A Terraform plan wants to replace the database | Pause deployment. Verify account, workspace, state mapping and changed attributes. Review backup and restore evidence before approving any replacement. |
| Kubernetes Pod is Running but receives no traffic | Check readiness, Service selectors, EndpointSlices and target port. Running describes process state and does not guarantee traffic eligibility. |
| Queue delivers a duplicate payment event | Use a stable event ID and an atomic deduplication or idempotency mechanism. Acknowledge after durable processing. Route repeated failures to a dead-letter queue for investigation. |
| Monthly spend jumps | Group costs by service, Region and tag. Compare usage with release dates and inspect transfer, NAT, idle resources and logging volume. Verify the reduction after the fix. |

## Priority 3 · Specialize after the first deployment

- **Event-driven systems** · SQS buffers work, SNS fans out notifications, EventBridge routes events and Step Functions coordinates workflows. Practise retries, backoff and duplicate handling.
- **Platform engineering** · Package a reusable Terraform module, add a Helm chart and explore Argo CD reconciliation. Explain how to revert a bad desired state in Git.
- **Hybrid networks** · Compare VPN and Direct Connect. Study route propagation, overlapping CIDRs, private DNS and redundant connectivity.
- **AI infrastructure** · Start with an inference API. Measure queue wait, time to first token, throughput, GPU memory, model loading time and cost per successful request. Compare a managed model API with hosting on GPU nodes. A CPU-only local test can validate request flow but cannot measure GPU performance.
- **Second cloud** · Translate the same design using the table below. Check provider-specific identity scope, network boundaries and availability guarantees before implementation.

| Capability | AWS | Azure | Google Cloud |
|---|---|---|---|
| Network | VPC | Virtual Network | VPC |
| VM | EC2 | Virtual Machines | Compute Engine |
| Workload identity | IAM role | Managed identity | Service account |
| Object storage | S3 | Blob Storage | Cloud Storage |
| Registry | ECR | Container Registry | Artifact Registry |
| Kubernetes | EKS | AKS | GKE |
| Monitoring | CloudWatch | Azure Monitor | Cloud Monitoring |

**Portfolio finish line** · Keep a diagram, reproducible setup, test report, failed release evidence, rollback instructions and cost cleanup checklist. Clearly label diagrams, local simulations and actual deployments. Be ready to explain which parts you personally tested.
