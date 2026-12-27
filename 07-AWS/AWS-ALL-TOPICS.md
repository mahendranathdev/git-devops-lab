# AWS for DevOps engineers | 20 practical lessons

**Goal** • Explain how an issue-tracking API gets deployed, serves requests, survives failure and stays within budget. Each lesson includes a practical task, a production problem and an interview answer. Tick a topic after you can demonstrate it.

[14-day plan](CLOUD-DEVOPS-STUDY-GUIDE.md) · [Foundations](AWS-FOUNDATIONS.md) · [IAM deep dive](AWS-IAM.md) · [Networking](AWS-ARCHITECTURE.md) · [Interview workbook](DEVOPS-WORKBOOK.md) · [Service reference](AWS-SERVICES-REFERENCE.md) · [System design](AWS-SYSTEM-DESIGN.md)

## How to practise

Run local commands from the repository root in Bash. Use a lab VM. The two Floci scripts have different requirements. The IAM exercise starts an isolated container on port 14566. The storage exercise expects your Floci AWS instance on port 4566. Read scripts before running them.

**Optional AWS inspections** use the function below. They call a real account and may incur request charges. Use only an authorized read-only sandbox profile. Change the profile, Region and sample names to match your sandbox. Skip these blocks if you only have Floci. Do not publish account IDs, logs, policies or infrastructure details.

```bash
lab_read() {
  aws --profile lab-readonly --region ap-south-1 --no-cli-pager "$@"
}
lab_read sts get-caller-identity
```

Verify the account and role before continuing. Empty output may mean the wrong Region. AccessDenied is evidence about this caller, not proof that the resource is absent.

## Follow a request

```mermaid
flowchart TD
    C[Client] -->|DNS lookup| D[Route 53]
    D -->|ALB address| C
    C -->|HTTPS 443| L[Public ALB with ACM]
    L -->|Port 8000| A[Private API in AZ A]
    L -->|Port 8000| B[Private API in AZ B]
    A --> R[Private RDS endpoint]
    B --> R
    A --> E[S3 gateway endpoint]
    B --> E
    E --> S[Report objects]
```

The client resolves a name and then connects to the load balancer. Route 53 does not proxy the HTTP request. The API stores transactional data in RDS and exported reports in S3. Application tasks have their own IAM identity. Permit only the required traffic between layers.

## Part A · Infrastructure

### 01 Cloud fundamentals

A Region is a geographic deployment area. An Availability Zone is a separate failure domain within a Region. A subnet belongs to one AZ. A VPC spans a Region. On EC2 you maintain the guest OS. With RDS the provider handles more of the underlying platform, while you still own database access, restore objectives and application compatibility.

- [ ] **Practise** drawing the system above. Cross out AZ A. Mark every dependency that must remain reachable and estimate how much traffic AZ B can handle.
- **Incident** • Both web servers are running, but the application fails when one AZ goes down. Check where the database, NAT path and other shared dependencies live.
- **Interview 01. Does deploying two instances guarantee high availability?** No. They could share an AZ, a failing database or a bad release. Test failover with realistic load and measure recovery.

### 02 IAM and temporary credentials

Authentication identifies the caller. Authorization checks action, resource and request context. Trust controls who can assume a role. Permissions determine what the session may do. An applicable explicit deny overrides a conflicting allow. Prefer federated employee access with MFA and short-lived workload credentials.

```bash
# Local Docker, Bash, Python 3, curl and AWS CLI v2
bash 07-AWS/floci-iam-lab.sh
```

- [ ] **Practise** predicting the four checks. A report read should succeed. A private read, upload and bucket listing should be denied. [Review every command](AWS-IAM.md).
- **Incident** • STS succeeds but S3 returns 403. Check the runtime ARN, exact object path, role and bucket policies, endpoint restrictions and KMS permissions if encrypted with a customer key.
- **Interview 02. Why can a caller download but not list?** GetObject applies to object ARNs. ListBucket applies to the bucket ARN. One does not imply the other.

### 03 VPC networking

Start with 10.20.0.0/16. Allocate public subnets 10.20.1.0/24 and 10.20.2.0/24, private app subnets 10.20.11.0/24 and 10.20.12.0/24, and database subnets 10.20.21.0/24 and 10.20.22.0/24. Put each pair in separate AZs. Check for overlap with office networks before connecting them.

| Layer | Typical IPv4 route | Inbound security group rule |
|---|---|---|
| Public ALB | Default route to internet gateway | HTTPS from intended clients |
| Private app | NAT for external dependencies or appropriate service endpoints | TCP 8000 from ALB security group |
| Private database | Local routes for app access, no internet default needed | PostgreSQL 5432 from app security group |

Security groups are stateful. Network ACLs are stateless and need return traffic rules. A public subnet route alone does not give an EC2 instance a public IPv4 address.

```bash
# Optional AWS inspections
lab_read ec2 describe-subnets --query 'Subnets[].[VpcId,SubnetId,AvailabilityZone,CidrBlock]'
lab_read ec2 describe-route-tables --query 'RouteTables[].[RouteTableId,Associations,Routes]'
```

- [ ] **Practise** matching each subnet to its effective route table, including the VPC main table for implicit associations.
- **Incident** • Private hosts cannot download packages. Resolve the repository hostname, inspect the app subnet route, NAT availability, public NAT subnet route to the internet gateway, egress and return ACLs.
- **Interview 03. Can private EC2 reach S3 without NAT?** Yes. Configure an S3 gateway endpoint on the appropriate route tables and check IAM, endpoint and bucket policies.

### 04 EC2, AMIs and Systems Manager

An AMI supplies a boot image. An instance type determines compute capacity. A launch template captures repeatable settings such as image, instance profile and user data. Prefer a managed session through Systems Manager where configured. This requires a functioning agent, permissions and service connectivity.

```bash
# On an authorized Linux lab VM
uptime
free -h
df -hT
df -i
systemctl --failed
ss -lnt
```

- [ ] **Practise** finding the listening application port and identifying the filesystem containing /var with `findmnt -T /var`.
- **Incident** • A new instance passes EC2 checks but the API is unavailable. Inspect cloud-init logs privately, service status, listening address and the local HTTP response before changing firewall rules.
- **Interview 04. How do you deploy a patched fleet?** Build a tested AMI, publish a new launch template version, replace a small batch, verify health and continue gradually. Retain the previous version for rollback.

### 05 S3, EBS and EFS

| Service | Storage interface | Typical use | First diagnostic |
|---|---|---|---|
| S3 | Object API | Reports and backups | Caller, bucket, object key and policy |
| EBS | Block device in an AZ | VM root or data disk | Device, partition, LVM and filesystem sizes |
| EFS | Shared NFS filesystem | Shared application files | Mount target, DNS, NFS port 2049 and file permissions |

```bash
# On your existing Floci VM
curl -fsS http://127.0.0.1:4566/_floci/health
bash 07-AWS/floci-s3-lab.sh
# Local storage inspection
lsblk -f
findmnt -T /var
df -hT /var
```

- [ ] **Practise** confirming the downloaded bytes match and the temporary object and bucket are removed.
- **Incident** • EBS was expanded but /var still reports the original size. Compare block device, partition, PV, LV and filesystem layers. Grow only the layers present. XFS grows using a mounted path, ext4 typically uses the device. Never format a populated disk to extend it.
- **Interview 05. Why is a snapshot insufficient as a backup plan?** Recovery depends on consistency, retention, access, keys and a tested procedure. Restore separately and verify application data.

### 06 Load balancing and Auto Scaling

An ALB uses HTTP rules for hosts and paths. An NLB handles transport-level traffic such as TCP and UDP. A listener accepts connections. A target group defines destinations and health checks. An Auto Scaling group manages minimum, desired and maximum capacity. Scaling needs time for boot and readiness.

```bash
lab_read elbv2 describe-target-groups --query 'TargetGroups[].[TargetGroupArn,Port,HealthCheckPath]'
# Replace the example value with a returned ARN
lab_read elbv2 describe-target-health --target-group-arn 'REPLACE_WITH_ARN'
lab_read autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[].[AutoScalingGroupName,MinSize,DesiredCapacity,MaxSize]'
```

- [ ] **Practise** comparing the target port and health path with what the API serves. Read the reason code for each unhealthy target.
- **Incident** • An ALB returns 503. Identify whether the ALB or the app produced it. Check listener rules, registered targets and target states. If all registered targets are unhealthy, ALB can fail open. Do not infer the cause from the code alone.
- **Interview 06. Why might CPU scaling fail to fix latency?** Requests can queue behind database connections or a slow dependency while CPU stays low. Inspect request rate, queue wait and downstream latency.

### 07 Route 53, ACM and CloudFront

Route 53 hosts DNS records. An alias can point a domain to an ALB or CloudFront. ACM manages certificates for supported integrations. CloudFront caches eligible content near clients. The cache key determines which requests share a response. Keep personalized responses out of a shared cache unless securely partitioned.

```bash
# Public example for learning DNS and TLS
dig +short example.com A
curl -sSI --max-time 10 https://example.com/
openssl s_client -connect example.com:443 -servername example.com </dev/null 2>/dev/null |
  openssl x509 -noout -subject -issuer -dates
```

- [ ] **Practise** separating the DNS answer, TLS certificate dates and HTTP response. These are public example checks, independent of AWS credentials.
- **Incident** • One office sees the old site. Compare authoritative and recursive DNS answers and TTLs. If both reach the same destination, compare CDN cache headers and application revisions.
- **Interview 07. Where should the certificate live?** For an ALB use ACM in the load balancer Region. A CloudFront viewer certificate in ACM must be in us-east-1.

### 08 RDS, Aurora and DynamoDB

Use a relational database for joins, constraints and transactions such as issue ownership. Aurora provides MySQL-compatible or PostgreSQL-compatible clusters. DynamoDB models known access patterns with partition and optional sort keys. A badly distributed partition key can concentrate traffic.

```bash
lab_read rds describe-db-instances --query 'DBInstances[].[DBInstanceIdentifier,Engine,DBInstanceStatus,MultiAZ,StorageType]'
lab_read rds describe-db-clusters --query 'DBClusters[].[DBClusterIdentifier,Engine,Status]'
```

- [ ] **Practise** marking the writer endpoint, reader path and backup destination on the diagram.
- **Incident** • After scaling from 4 to 12 app replicas, database connections run out. At 20 connections per replica the possible total grew from 80 to 240. Compare actual connection limits, pools, long queries and locks.
- **Interview 08. Can a Multi-AZ standby serve reads?** A traditional Multi-AZ DB instance standby is for failover. Multi-AZ DB clusters have readable instances. Check the deployment type before recommending read scaling.

## Part B · Delivery and operations

```mermaid
flowchart TD
    G[Pull request] --> T[Tests and Terraform plan]
    T -->|Approved merge| B[Build and scan image]
    B --> E[ECR digest]
    E --> S[Staging deployment]
    S --> H{Business request passes?}
    H -->|No| F[Stop release]
    H -->|Yes| A[Production approval]
    A --> P[Gradual rollout]
    P --> M{Error budget healthy?}
    M -->|No| R[Restore known good version]
    M -->|Yes| C[Complete rollout]
```

### 09 Terraform and CloudFormation

Infrastructure as code makes a network or service reproducible. Terraform providers communicate with APIs, modules bundle resources, variables accept inputs and outputs expose results. State connects configuration addresses to real objects. Protect it with encryption, access controls, versioning and locking where supported. CloudFormation manages AWS resources as stacks and provides change sets for review.

```bash
# Local calculation only. This lab requires Terraform 1.3 or newer.
cat 07-AWS/network/main.tf
terraform -chdir=07-AWS/network init -backend=false
terraform -chdir=07-AWS/network validate
terraform -chdir=07-AWS/network plan
# Deliberately duplicate subnet 1. Expect validation to fail.
terraform -chdir=07-AWS/network plan -var='subnet_numbers={public_a=1,public_b=1,app_a=11,app_b=12,db_a=21,db_b=22}'
```

- [ ] **Practise** comparing the valid plan to lesson 03. The exercise calculates six CIDRs and does not create a VPC. Change public_b back to 2.
- **Incident** • A plan proposes replacing a database. Pause, verify account, workspace, backend, resource address and replacement reason. Review recovery evidence before any approval. Never force-unlock while another run may be active.
- **Interview 09. What is drift?** The deployed configuration differs from the declared intent. Investigate who changed it, then either codify the approved change or reconcile it safely.

### 10 ECR, ECS, Fargate and EKS

ECR stores container images. ECS uses task definitions and services. Fargate supplies managed compute. EKS runs a managed Kubernetes control plane. Learn Kubernetes Deployments, Services, probes, requests, limits and persistent storage locally before paying for a cluster.

```bash
# Local Docker
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
docker stats --no-stream
# Local Kubernetes only. Check context before continuing.
kubectl config current-context
kubectl get deploy,pods,svc,endpointslices -n default
kubectl get events -n default --sort-by=.metadata.creationTimestamp
```

- [ ] **Practise** matching Pod labels to a Service selector and checking whether ready addresses appear in EndpointSlices. Skip Kubernetes until you have a local cluster.
- **Incident** • ImagePullBackOff requires checking image name, registry credentials, connectivity and Pod events. CrashLoopBackOff indicates repeated process failure. Inspect prior container logs with `kubectl logs POD_NAME --previous` in the correct namespace.
- **Interview 10. Which ECS role reads S3?** Application code uses the task role. The execution role handles platform actions such as pulling an image for Fargate.

### 11 Jenkins, GitHub Actions and AWS delivery tools

CI runs tests and builds an artifact. Delivery promotes a tested artifact through environments. Jenkins and GitHub Actions orchestrate jobs. CodePipeline can coordinate stages, CodeBuild can build and test, and CodeDeploy supports deployment strategies for supported targets. Use temporary cloud credentials and separate trusted deployment jobs from untrusted pull requests.

```bash
# Local Python 3 simulation
python3 07-AWS/cloud-drill.py
```

- [ ] **Practise** recording which release first breaks issue 101, which endpoint still passes and which release restores it.
- **Incident** • The pipeline shows success but customers cannot read issues. Check the deployed digest, test a known business record, pause promotion and restore the last compatible version if safe. Check schema changes before rolling back.
- **Interview 11. Blue-green versus canary?** Blue-green keeps separate environments and switches traffic. Canary exposes a small portion first. Define success thresholds and rollback steps before either release.

### 12 CloudWatch, CloudTrail, Prometheus and Grafana

CloudWatch collects metrics and logs and evaluates alarms. CloudTrail records supported API activity. Prometheus stores time-series metrics. Grafana visualizes data from sources. Track traffic, error rate, latency and saturation alongside deployment markers. Avoid using request IDs as metric labels. Keep them in logs or traces.

```bash
lab_read cloudwatch describe-alarms --state-value ALARM --query 'MetricAlarms[].[AlarmName,StateUpdatedTimestamp]'
lab_read cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=StopInstances --max-items 10 --query 'Events[].[EventTime,Username,EventId]'
```

- [ ] **Practise** defining a 99.9% successful-request objective. With 100,000 eligible requests, the error budget is 100 failures. Specify the time window and exclusions.
- **Incident** • An instance stopped overnight. Check management events in the correct Region, identify the principal and correlate with scheduled automation. CloudTrail event history covers 90 days of management events. S3 object activity requires suitable data-event logging.
- **Interview 12. How does this compare to Nagios?** A host check can stay green while customer requests fail. Add synthetic transactions, error rate and response-time percentiles alongside host health.

### 13 KMS, Secrets Manager, WAF and security controls

KMS controls use of encryption keys. Secrets Manager stores secret values and supports rotation. Parameter Store holds configuration and can store encrypted values. WAF evaluates web requests. GuardDuty provides threat findings. AWS Config records supported configuration changes and evaluates configured rules.

```bash
# Metadata only. Do not print secret values.
lab_read secretsmanager list-secrets --query 'SecretList[].[Name,RotationEnabled,LastChangedDate]'
lab_read kms list-aliases --query 'Aliases[].AliasName'
```

- [ ] **Practise** designing separate build, deployment and runtime roles. Mark which one needs the database secret and how its application refreshes it.
- **Incident** • Login failures begin after rotation. Check secret version labels, database credential validity, application caching and pool refresh. Avoid printing credentials while debugging.
- **Interview 13. Why can a role read an S3 policy but fail to decrypt data?** Reading policy metadata and reading encrypted objects are separate actions. Check object access plus the relevant KMS key authorization.

## Part C · Distributed systems and recovery

### 14 Lambda and API Gateway

API Gateway handles HTTP entry, routing and authorization. Lambda runs code in response to events. Every concurrent execution consumes capacity. Size timeouts and retries around downstream limits. Reused execution environments can cache clients, but durable state belongs in external storage.

- [ ] **Practise** estimating average concurrency. At 80 requests per second and 250 ms average duration, expect roughly 20 concurrent executions at steady load. Leave headroom for bursts.
- **Incident** • A client receives 504 but an order is created. Check integration latency, function logs and downstream work. A client timeout need not stop processing. Check the order ID before retrying.
- **Interview 14. Why use a queue?** Slow work can outlive the HTTP request. Return an accepted job ID, process it asynchronously and expose a status endpoint.

### 15 SQS, SNS, EventBridge and Step Functions

```mermaid
flowchart TD
    A[API accepts job] --> Q[SQS]
    Q --> W[Worker]
    W -->|Success| D[Store result]
    D --> N[SNS notifications]
    W -->|Retry after visibility timeout| Q
    Q -->|Receive limit reached| L[Dead-letter queue]
```

SQS buffers messages. SNS distributes publications to subscribers. EventBridge routes matching events to targets. Step Functions coordinates multi-step workflows with state and error handling. A worker deletes the SQS message after completing durable work.

- [ ] **Practise** walking through a worker crash after saving data but before deleting the message. Use a unique job ID and an atomic duplicate check to avoid repeating the side effect.
- **Incident** • Oldest message age rises. Compare incoming rate, successful completions, visibility timeout, downstream throttling and dead-letter count. Resolve the fault before redriving messages.
- **Interview 15. How long to drain 12,000 messages?** With 50 completions and 30 arrivals per second, net drain is 20 per second. Allow about 600 seconds if rates stay constant.

#### Bonus interview drill · Lambda processing SQS batches

Your issue tracker queues exports. A standard queue delivers jobs A, B and C in one batch. A and C finish, but B has invalid input. Use this incident to practise explaining the failure, the fix and how you would verify it.

1. **Why did A and C run twice?** By default, a failed invocation makes the whole batch eligible for retry after the visibility timeout. Check whether the same message IDs returned with higher `ApproximateReceiveCount` values.
2. **How would you retry only B?** Enable `ReportBatchItemFailures` on the event source mapping. Catch errors per record and return the failed SQS message IDs. If B's message ID is `id-b`, return the following response.

   ```json
   {"batchItemFailures":[{"itemIdentifier":"id-b"}]}
   ```

3. **What if the handler throws after building that response?** Lambda receives no successful response and treats the entire batch as failed. Test both a caught record error and an uncaught invocation error.
4. **What changes for a FIFO queue with all three jobs in one message group?** Stop at B. Return B and the unprocessed C as failures so C cannot overtake B.
5. **The function timeout is 30 seconds with no batching window. What visibility timeout would you start with?** AWS recommends at least six times the function timeout, so use at least 180 seconds here. This allows time for throttling retries.
6. **Can you set the function timeout to 60 seconds while queue visibility is 45 seconds?** Lambda rejects this combination when creating or updating the mapping. Increase visibility first or shorten the function timeout if the work fits.
7. **Where should a permanently invalid B go?** Configure a dead-letter queue in the source queue's redrive policy. AWS recommends starting with a maxReceiveCount of at least five. Inspect a sanitized failure sample and fix the input or consumer before replay.
8. **Why might the function show zero errors while jobs keep failing?** A valid partial response can count as a successful invocation. Publish a failed-record count and watch queue age and dead-letter queue depth alongside Lambda errors.
9. **Can the queue and function live in different accounts or Regions?** Different accounts can work with the required permissions. Both resources must be in the same Region. Check their ARNs before debugging the handler.
10. **How would you prove the fix?** In a disposable standard queue, send three test jobs and make B fail once. Confirm they arrived together in the first invocation. Trace the retry by message ID and verify one durable export per job. Keep duplicate protection because delivery can still repeat.

**Practice without AWS** · Write the failed IDs for the standard and FIFO cases before reading the answers. Then explain why a handler timeout changes the outcome.

**AWS references** · [SQS event source configuration](https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-configure.html) · [Partial batch responses and failure handling](https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-errorhandling.html)

### 16 Backups, disaster recovery and resilience

RPO is tolerable data loss measured in time. RTO is tolerable recovery time. Compare backup and restore, pilot light, warm standby and active-active approaches by cost and tested recovery. Replication can copy a bad deletion.

```bash
# Local file integrity exercise only
(
  set -eu
  d=$(mktemp -d)
  trap 'rm -f "$d/source" "$d/backup" "$d/restored"; rmdir "$d"' EXIT
  printf 'issue 101\n' > "$d/source"
  cp "$d/source" "$d/backup"
  cp "$d/backup" "$d/restored"
  cmp "$d/source" "$d/restored"
  echo "PASS: local bytes restored"
)
```

- [ ] **Practise** planning a separate database restore. Time provisioning, key access, restore, application checks and traffic cutover. The local checksum exercise covers only file integrity.
- **Incident** • Failure at 10:00, last recoverable record 09:42, service restored 10:35. Data loss is 18 minutes and recovery took 35 minutes. A 15-minute RPO was missed while a 60-minute RTO was met.
- **Interview 16. Does Multi-AZ replace backups?** No. Failover protects against some infrastructure failures. Independent recovery points protect against logical corruption and deletion.

### 17 Cost control and capacity

Use Cost Explorer to group spend by service, Region and usage type. Add owner and environment tags, budgets and anomaly notifications. Compare on-demand flexibility, commitments for predictable baseline usage and Spot for interruption-tolerant work. A budget alert is not a hard spending ceiling.

- [ ] **Practise** estimating 3 lab VMs for 6 hours per day over 20 days. That is 360 instance-hours. Multiply by the applicable rate, then add storage, addresses, logs, network and managed service charges.
- **Incident** • Costs continue after stopping EC2. Check EBS, snapshots, public IPv4 addresses, NAT gateways, load balancers, log retention and other Regions. Verify ownership before cleanup.
- **Interview 17. Is Spot suitable for a database primary?** Avoid depending on interruptible compute for an irreplaceable primary. Batch jobs that checkpoint and retry are better candidates.

### 18 Hybrid networking and multiple accounts

Site-to-Site VPN provides encrypted tunnels over IP. Direct Connect provides dedicated connectivity. Design encryption separately where required. Transit Gateway connects multiple networks through routing domains. Route 53 Resolver endpoints and forwarding rules support hybrid DNS. Organizations groups accounts and applies guardrails.

- [ ] **Practise** drawing an office resolver forwarding a private zone to inbound Resolver endpoints. Draw the return path and both UDP and TCP port 53 rules. Use fictitious addresses.
- **Incident** • An office can reach a private IP but cannot resolve its name. Compare the answer from the office resolver and an authorized VPC client. Check zone association, forwarding direction, route symmetry, endpoint security groups and caching.
- **Interview 18. Why can a VPN be up while traffic fails?** Tunnel status does not prove correct routes. Check advertised prefixes, overlap, return routes and traffic filters on both sides.

### 19 GitOps, Helm and platform engineering

Helm packages Kubernetes templates and values. Argo CD compares the declared Git state with cluster state and can reconcile differences. A platform team can provide tested defaults for resource limits, telemetry, identity and deployment checks.

```bash
# Local only, from a practice repo containing a chart at ./chart
helm lint ./chart
helm template issue-api ./chart | grep -E '^kind:'
git log -3 --oneline
```

- [ ] **Practise** explaining which Git revision, chart values and image digest identify one deployment. Never commit real secret values.
- **Incident** • A manual change disappears after synchronization. Compare live and desired manifests and inspect reconciliation history. Commit the approved correction to Git and verify the running workload.
- **Interview 19. How do you roll back GitOps?** Revert the faulty desired-state change through review, reconcile and check readiness plus business requests. Coordinate incompatible data migrations separately.

### 20 AI workloads and GPU infrastructure

Compare a managed model API such as Bedrock, managed hosting through SageMaker and self-managed GPU nodes on EC2 or EKS. Decide based on model availability, data requirements, throughput, latency, operational effort and cost.

```mermaid
flowchart TD
    U[Authenticated client] --> A[API with limits]
    A -->|Interactive| M[Model server]
    A -->|Batch| Q[Job queue]
    Q --> W[GPU worker]
    W --> S[Results in S3]
    M --> O[Latency and GPU metrics]
    W --> O
```

```bash
# Only on a compatible NVIDIA host with drivers installed
nvidia-smi
nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv
```

- [ ] **Practise** comparing a cold request with a warm request using synthetic data. Record queue time, time to first token, tokens per second, peak GPU memory and cost per completed request. A CPU-only Ollama lab can measure request flow but cannot establish GPU capacity.
- **Incident** • Requests fail with GPU out-of-memory errors. Correlate model size, context length, concurrent sequences, batch size and memory usage. Lower concurrency in a test environment and compare throughput, latency and quality before rollout.
- **Interview 20. Why can low GPU utilization coexist with high latency?** Requests may wait on queue scheduling, CPU tokenization, model loading or storage. Trace each stage before adding expensive replicas.

## Final practical exam

1. Draw the architecture without looking. Explain DNS, TLS, public and private routing, workload identity and storage.
2. Demonstrate a successful report read and three expected denials using the IAM lab.
3. Show the duplicate subnet validation failure and explain the fix.
4. Run the rollback drill. Explain why checking only the homepage missed the regression.
5. Write a short incident report with impact, timestamps, evidence, decision, recovery check and prevention. Clearly mark local simulations.
6. Estimate cost, identify persistent resources and explain how to restore the service within an agreed RTO and RPO.

## Technical references

- [AWS VPC public and private subnet design](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-example-private-subnets-nat.html)
- [ALB troubleshooting](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-troubleshooting.html)
- [RDS Multi-AZ options](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZ.html)
- [ECS IAM roles](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs-iam-role-overview.html)
- [CloudTrail event history](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/view-cloudtrail-events.html)
- [Terraform state locking](https://developer.hashicorp.com/terraform/language/state/locking)
- [Floci IAM](https://floci.io/floci/services/iam/) · [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html)
