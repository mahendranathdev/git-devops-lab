# AWS production system design for DevOps

## Design method
Ask for traffic, latency, data consistency, availability, RPO/RTO, security, budget and team skills. Estimate requests/sec, storage growth and bandwidth. Draw request and failure paths. Choose the simplest architecture meeting requirements. Document tradeoffs, monitoring, rollback and ownership. All designs below are exercises, not deployed systems.

## 1. Highly available three-tier application
```mermaid
flowchart TD
 U[Users] --> DNS[Route 53]
 DNS --> CF[CloudFront and WAF]
 CF --> ALB[Public ALB across two AZs]
 ALB --> A[Private app AZ A]
 ALB --> B[Private app AZ B]
 A --> DB[RDS writer endpoint]
 B --> DB
 DB -. replication .-> S[Multi-AZ standby]
 A --> C[ElastiCache]
 B --> C
 A --> O[S3 via gateway endpoint]
 B --> O
```
Use private app and database subnets; public ALB subnets have internet gateway routes. App security group accepts only ALB security group on app port; database accepts only app security group on database port. Private app outbound internet uses NAT if required; per-AZ NAT avoids a shared AZ dependency. Use IAM roles, ACM TLS, Secrets Manager, KMS, CloudWatch alarms and backups. Standard RDS Multi-AZ instance standby is for failover, not read scaling. Use read replicas for read scaling when eventual consistency is acceptable.
Failure: ALB 503: inspect healthy targets, readiness, target port and security groups. Database failover: verify writer DNS, reconnect behavior and transaction safety. Verify synthetic reads and writes after recovery.

## 2. Container CI/CD
```mermaid
flowchart LR
 G[GitHub] --> CI[Actions or CodePipeline and CodeBuild]
 CI --> R[ECR immutable digest]
 R --> D[ECS or EKS deployment]
 D --> T[Smoke tests and CloudWatch]
 T --> P[Promote or rollback]
```
Use OIDC for CI identity, scan dependencies and images, promote the same digest, isolate environments and gate on health plus data correctness. ECS is simpler for AWS-native orchestration; EKS fits Kubernetes requirements but adds operational complexity. Use compatible database migrations. Failure: image pull error, inspect task execution role or node identity, registry endpoint, architecture and digest. Roll back to known-good compatible release.

## 3. Serverless asynchronous order processing
```mermaid
flowchart LR
 U[Client] --> A[API Gateway]
 A --> L[Lambda API]
 L --> Q[SQS]
 Q --> W[Lambda worker]
 W --> D[DynamoDB]
 Q -. repeated failures .-> DLQ[Dead-letter queue]
 W --> E[EventBridge]
 E --> N[SNS notifications]
```
Return accepted status only after durable enqueue. Use idempotency keys and conditional writes, bounded concurrency, visibility timeout appropriate to processing, DLQ and controlled replay. If writing a database and publishing an event must be atomic, consider a transactional outbox. Monitor oldest message age, errors and throttles. Failure: duplicate delivery is possible; prove retries do not duplicate business effects.

## 4. Static website and private object delivery
```mermaid
flowchart LR
 U[Browser] --> D[Route 53]
 D --> C[CloudFront and ACM]
 C --> S[Private S3 REST origin via OAC]
```
Block public S3 access, restrict bucket policy to the distribution, use versioned assets and short cache lifetime for entry HTML. For private user downloads authorize first and use signed URLs as appropriate. Failure: 403 check origin access control, bucket policy and KMS policy. Stale content: check cache key, TTL and asset version. Do not use S3 website endpoint with OAC.

## 5. Multi-account and hybrid ISP connectivity
```mermaid
flowchart TD
 O[Office or data center] --> V[VPN or Direct Connect]
 V --> T[Transit Gateway]
 T --> P[Production VPC]
 T --> N[Nonproduction VPC]
 T --> H[Shared services VPC]
 A[Organizations and Control Tower] -. governance .-> P
 A -. governance .-> N
 P --> L[Central audit account]
 N --> L
```
Separate accounts, non-overlapping CIDRs, scoped route tables, redundant links, DNS conditional forwarding, centralized CloudTrail and security findings. SCPs constrain permissions, not grant them. Failure: office cannot reach private app: compare BGP advertisements, tunnel status, TGW associations, return routes, SG and NACL. Avoid exposing private systems to troubleshoot.

## 6. Disaster recovery
Choose backup/restore, pilot light, warm standby or active-active according to RPO/RTO and cost. Multi-AZ protects against many AZ failures but is not regional DR. Use cross-region backups where required, replicate images/configuration, prepare DNS failover and test restores in isolation. Protect backup account and keys. Measure actual data loss and recovery time; validate business transactions, not just server status.

## 7. Observability platform
Application and infrastructure emit metrics, logs and traces to CloudWatch or OpenTelemetry collectors with managed Prometheus/Grafana where appropriate. Correlate release digest and request IDs; keep IDs out of metric labels. Alert on user-facing errors, latency, saturation and queue age. CloudTrail records API actions, not application request logs. Use EventBridge to route operational events to approved workflows; verify impact before remediation.

## 8. Capacity and cost exercise
At 200 requests/sec and 250 ms average latency, approximate in-flight requests = 50 (Little's law under steady state). At 2 KB per request body, ingress payload is about 400 KB/sec before overhead. At 10 GB/day log ingestion, 30 days yields 300 GB raw before compression and retention effects. Load-test to size instances; do not infer CPU or database capacity from request count alone. Compare NAT, endpoints, transfer, logs, idle load balancers and database costs. Set budget alerts before real cloud labs.

## Practical exercises
1. Local Floci: run the existing S3 lab with dummy credentials and verified loopback endpoint; record upload/download integrity. Check emulator support before trying additional APIs. It does not prove real IAM, AZ failover or networking.
2. Terraform: use network/main.tf to calculate six nonoverlapping subnets; draw routes and security group relationships. This module creates no cloud resources.
3. Docker: use the existing workbook isolated Compose lab; check a valid route and a deliberately wrong route. Record evidence.
4. Python: run cloud-drill.py and explain why a green homepage is insufficient.
5. Real AWS optional: use an authorized sandbox, MFA, budget alerts, least privilege, explicit region and cleanup plan. NAT, ALB, EKS, databases and public IPv4 may incur charges even when idle. No live provisioning commands are supplied here.
6. Read-only investigation: use AWS-SERVICES-REFERENCE.md CLI examples, then inspect target health with aws elbv2 describe-target-health --target-group-arn <approved-arn>. Never paste credentials or customer data into notes.

## 20 system design interview questions and answers
1. Why two AZs? Reduce single-AZ dependency; verify capacity and routing in surviving zone.
2. ALB vs NLB? HTTP host/path routing versus transport-level TCP/UDP/TLS requirements.
3. NAT vs IGW? NAT provides outbound IPv4 translation for private hosts; IGW enables internet routing for appropriately addressed resources.
4. SG vs NACL? Stateful resource-level allow rules versus stateless subnet-level allow/deny rules.
5. S3 vs EBS vs EFS? Objects versus block device versus shared NFS.
6. ECS vs EKS? AWS-native task orchestration versus Kubernetes ecosystem and API.
7. Fargate vs EC2? Managed container compute versus control of underlying instances.
8. RDS Multi-AZ vs read replica? Availability/failover versus read scaling; specific cluster variants differ.
9. SQS vs SNS vs EventBridge? Queue buffering versus fan-out notifications versus event routing.
10. How avoid duplicate orders? Idempotency key and atomic conditional write; verify retries.
11. How secure CI? Short-lived OIDC role, scoped trust and permissions, reviewed deployment.
12. How roll back? Promote immutable digests; restore compatible version and verify business operations.
13. How detect a bad deployment? Compare error rates, latency and synthetic data checks with baseline.
14. How troubleshoot 502? Compare ALB logs, backend response/reset, protocol and target logs.
15. How troubleshoot private EC2 internet access? Check subnet route, NAT, IGW, security and DNS.
16. How reduce cloud costs? Measure utilization and transfer, rightsize, review retention and verify SLOs.
17. How handle region failure? Choose DR strategy by RPO/RTO; rehearse restore and routing.
18. How prevent public bucket exposure? Block public access, scoped policy, Config checks and audit.
19. How design for spikes? Cache reads, queue asynchronous work, autoscale on meaningful metrics and protect dependencies.
20. How explain design in an interview? Requirements, diagram, tradeoffs, security, failure modes, monitoring and verified recovery.

## References
- https://aws.amazon.com/architecture/
- https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html
- https://aws.amazon.com/solutions/
- https://docs.aws.amazon.com/
