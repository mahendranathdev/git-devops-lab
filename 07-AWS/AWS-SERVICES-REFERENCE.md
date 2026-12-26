# AWS services for DevOps: field reference

Study order: networking, IAM, compute, storage, databases, containers, CI/CD, observability, messaging, governance, cost. This is a broad DevOps-focused selection, not the entire AWS product catalog. Availability and pricing vary by region. Terraform is not an AWS service.

## Compute

| Service | Purpose / when to use | First operational check |
|---|---|---|
| EC2 | VMs with OS control | inspect instance status and cloud-init |
|  use Auto Scaling for replaceable nodes | See preceding service guidance | Review documented limits and failure modes |
| Lambda | event-driven functions | check timeout, concurrency and execution role |
| Lightsail | simplified VM hosting | use for small predictable workloads |
| Batch | queued batch jobs | inspect job dependencies and compute capacity |
| Elastic Beanstalk | managed application deployment | inspect environment events and underlying resources |
| Auto Scaling | adjust EC2 fleet capacity | check scaling activities and health checks |

## Networking

| Service | Purpose / when to use | First operational check |
|---|---|---|
| VPC | isolated regional network | inspect subnet routes and CIDRs |
| Route 53 | DNS and routing | compare authoritative answers and TTL |
| CloudFront | edge CDN | inspect cache key and origin errors |
| ELB (ALB/NLB) | HTTP or transport load balancing | inspect target health and listener rules |
| NAT Gateway | outbound IPv4 for private subnets | check routes and AZ dependency |
| Internet Gateway | internet routing for VPC | check public IP and route |
| Transit Gateway | hub for connected networks | inspect attachment and route propagation |
| Direct Connect | dedicated connectivity | check BGP and redundant path |
| Site-to-Site VPN | encrypted network tunnels | check tunnel status and routes |
| PrivateLink | private service connectivity | check endpoint DNS and security groups |
| API Gateway | managed API front door | inspect integration latency and throttles |
| Global Accelerator | global TCP/UDP entry | check endpoint health |
| VPC Lattice | service-to-service connectivity | check service network and auth policy |

## Storage

| Service | Purpose / when to use | First operational check |
|---|---|---|
| S3 | object storage | check bucket policy, versioning and lifecycle |
| EBS | AZ-scoped block volumes | check attachment, filesystem and IOPS |
| EFS | shared NFS filesystem | check mount targets and TCP 2049 |
| FSx | managed specialized file systems | check protocol, DNS and throughput |
| Storage Gateway | hybrid storage | check appliance and connectivity |
| DataSync | managed data transfer | check task errors and permissions |

## Databases

| Service | Purpose / when to use | First operational check |
|---|---|---|
| RDS | managed relational databases | check connections, failover and backups |
| Aurora | managed relational cluster | check writer endpoint and replica lag |
| DynamoDB | key-value and document database | check partition keys and throttling |
| ElastiCache | managed caching | check evictions, hit rate and memory |
| MemoryDB | durable in-memory database | check cluster health and replication |
| Redshift | analytics warehouse | check query queues and workload |
| DocumentDB | document database | check connections and compatibility |
| Neptune | graph database | check query latency and cluster endpoints |

## Containers

| Service | Purpose / when to use | First operational check |
|---|---|---|
| ECS | AWS container orchestration | check task stop reason and service events |
| EKS | managed Kubernetes control plane | check pods, nodes, endpoints and add-ons |
| ECR | container registry | check image digest, pull permissions and scan |
| Fargate | managed compute for ECS/EKS | check task or pod sizing and networking |
| App Runner | managed web application hosting | check deployment logs and health |

## Security

| Service | Purpose / when to use | First operational check |
|---|---|---|
| IAM | identity and authorization | check caller, action, resource and explicit deny |
| KMS | managed encryption keys | check key policy and grants |
| Secrets Manager | secret storage and rotation | check secret version and application cache |
| SSM Parameter Store | configuration and secure strings | check parameter path and KMS access |
| WAF | HTTP request filtering | inspect sampled requests and rule matches |
| Shield | DDoS protection | review attack telemetry and response plan |
| GuardDuty | threat detection | triage findings and preserve evidence |
| Security Hub | security findings aggregation | assign remediation owner |
| Inspector | vulnerability management | prioritize exploitable findings |
| Macie | sensitive S3 data discovery | review findings and access |
| ACM | TLS certificates | check hostname, validation and renewal |
| IAM Identity Center | workforce access | check assignments and permission sets |
| Cognito | application user identity | check token issuer, audience and expiry |
| Network Firewall | network traffic filtering | check route symmetry and rule logs |
| Verified Permissions | application authorization | check policy and principal context |

## Delivery and IaC

| Service | Purpose / when to use | First operational check |
|---|---|---|
| CodePipeline | release orchestration | check failed stage and artifact |
| CodeBuild | managed build execution | check buildspec, role and logs |
| CodeDeploy | deployment automation | check lifecycle hooks and rollback |
| CloudFormation | declarative infrastructure | inspect stack events and change sets |
| CDK | code-based CloudFormation authoring | synthesize and review template |
| Service Catalog | approved infrastructure products | check constraints and versions |
| Terraform (external) | multi-provider infrastructure as code | review plan, state and locking |

## Observability

| Service | Purpose / when to use | First operational check |
|---|---|---|
| CloudWatch | metrics, logs and alarms | check dimensions, time window and missing data |
| CloudTrail | API activity auditing | check actor, event and trail coverage |
| X-Ray | distributed tracing | inspect slow dependencies and sampling |
| AWS Config | resource configuration history and rules | inspect drift and compliance |
| Managed Prometheus | managed metrics backend | check ingestion and label cardinality |
| Managed Grafana | managed dashboards | check data source access |
| OpenSearch Service | search and log analytics | check disk watermarks and shard health |
| Health Dashboard | AWS service and account events | correlate with application symptoms |

## Messaging and integration

| Service | Purpose / when to use | First operational check |
|---|---|---|
| SQS | durable message queue | check age, visibility timeout and DLQ |
| SNS | publish-subscribe notifications | check subscription and delivery policy |
| EventBridge | event routing and scheduling | check rule matching and target failures |
| MSK | managed Kafka | check consumer lag and broker capacity |
| Kinesis Data Streams | stream ingestion | check shard throughput and iterator age |
| Step Functions | workflow orchestration | inspect failed state and retry policy |
| Amazon MQ | managed message brokers | check connections and queue depth |
| SES | email delivery | check identity verification, bounce and quotas |

## Governance and recovery

| Service | Purpose / when to use | First operational check |
|---|---|---|
| Systems Manager | fleet operations and sessions | check agent, instance role and endpoints |
| Organizations | multi-account governance | check SCP restrictions |
| Control Tower | account landing zone | check guardrails and account enrollment |
| AWS Backup | central backup policies | check recovery points and restore tests |
| Elastic Disaster Recovery | server recovery replication | check replication lag and recovery drills |
| Resource Access Manager | resource sharing | check principals and invitations |
| Trusted Advisor | account recommendations | review findings against requirements |
| Resilience Hub | resilience assessment | validate recovery assumptions |

## Cost and AI

| Service | Purpose / when to use | First operational check |
|---|---|---|
| Budgets | budget alerts | check thresholds |
|  alerts are not spending caps | See preceding service guidance | Review documented limits and failure modes |
| Cost Explorer | cost analysis | group by service, account and tags |
| Compute Optimizer | resource sizing recommendations | validate performance before resizing |
| Savings Plans | usage commitment discounts | review utilization and commitment risk |
| Bedrock | managed foundation model APIs | check model access, data handling and quotas |
| Amazon Q Developer | AI development assistance | review generated code and never expose secrets |

## Read-only AWS CLI investigation
Use an authorized sandbox profile and region; verify identity first. These commands do not create resources. For Floci, use the verified local endpoint and dummy credentials as in AWS-FOUNDATIONS.md; not all APIs are emulated.

```bash
aws sts get-caller-identity
aws ec2 describe-vpcs
aws ec2 describe-route-tables
aws ec2 describe-instances
aws elbv2 describe-target-groups
aws s3api list-buckets
aws rds describe-db-instances
aws ecs list-clusters
aws eks list-clusters
aws cloudwatch describe-alarms
aws cloudtrail lookup-events --max-results 10
```

## Official references
- https://aws.amazon.com/products/
- https://docs.aws.amazon.com/
- https://docs.aws.amazon.com/cli/latest/reference/
- https://aws.amazon.com/architecture/
- https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html
