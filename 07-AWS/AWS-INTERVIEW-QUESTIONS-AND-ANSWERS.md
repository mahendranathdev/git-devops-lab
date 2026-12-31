# AWS interview practice for Linux administrators moving into DevOps

**60 questions · 60 model answers · 60 follow-ups**  
Prepared 31 December 2026 for cloud support and junior DevOps interviews. [Open the practical labs](AWS-PRACTICAL-TRACK.md).

## Start with a 15-minute mock interview

Answer **1, 5, 15, 21 and 38** aloud. Allow one minute to answer, one minute for the follow-up and one minute to compare with the model answer. First say what you would check, what each result would mean and how you would confirm recovery. When discussing experience, distinguish production work, lab work and proposed designs.

| Score per question | What you demonstrated |
|---|---|
| 0 | Could not explain the key idea |
| 1 | Explained the concept |
| 2 | Added an appropriate diagnostic or design decision |
| 3 | Explained evidence, verification and one trade-off |

Record the date, score out of 15 and one answer to repeat tomorrow. For the next six sessions, take one section per night.

- 1–10 · [Linux, DNS and EC2](#linux-dns-and-ec2)
- 11–20 · [VPC, load balancing and scaling](#vpc-load-balancing-and-scaling)
- 21–30 · [IAM, S3 and delivery](#iam-s3-and-delivery)
- 31–40 · [Storage, databases and recovery](#storage-databases-and-recovery)
- 41–50 · [Containers, serverless and queues](#containers-serverless-and-queues)
- 51–60 · [Monitoring, architecture and interview stories](#monitoring-architecture-and-interview-stories)

## How to read the evidence

Public candidate reports are personal accounts, not verified employer transcripts or a worldwide frequency ranking. **Reported theme** means the topic appeared in the linked account. **Discussion theme** means a community member suggested it. **Practice scenario** means an original extension for this role. All prompts, follow-ups and model answers are written for this guide. Technical references appear after each section. No login-only material or private question banks were used.

- S1 · [LinkedIn · Sourabh Ojha, Bengaluru AWS DevOps interview](https://www.linkedin.com/posts/sourabhojha25_devops-aws-terraform-activity-7347340336450457600-dHIP)
- S2 · [LinkedIn · Pratiksha Ahirwar, architecture interview reflections](https://www.linkedin.com/posts/pratiksha-ahirwar-482a87196_my-devops-engineer-interview-reflections-activity-7429479656673841152-8Wdh)
- S3 · [Reddit r/csMajors · Cloud Support internship account](https://www.reddit.com/r/csMajors/comments/1td7neo/aws_cloud_support_engineer_intern_interview/)
- S4 · [Reddit r/devops · debugging discussion, not a candidate transcript](https://www.reddit.com/r/devops/comments/1fs9y2h)
- S5 · [GeeksforGeeks · AWS campus interview account](https://www.geeksforgeeks.org/interview-experiences/amazon-web-servicesaws-interview-experience-on-campus/)
- S6 · [Glassdoor · Dublin cloud support, Windows and networking](https://www.glassdoor.com/Interview/BSOD-You-have-a-windows-server-that-restart-every-now-and-then-Before-it-restart-it-displays-a-Blue-screen-how-do-you-in-QTN_4688987.htm)
- S7 · [Glassdoor · Dallas–Fort Worth cloud support interview collection](https://www.glassdoor.com/Interview/dallas-fort-worth-tx-united-states-cloud-support-engineer-ii-interview-questions-SRCH_IL.0%2C34_KO35%2C60.htm)

## Worked follow-up · Question 5

**Interviewer:** You have checked the security group. SSH still times out. What evidence do you want before changing anything?

**Candidate:** I would first confirm whether this is one client or everyone and whether the target is public or private. For a public host I would compare my current source IP with the rule, verify the subnet's actual route table and check the return path through the network ACL. If an approved Systems Manager session works, I would inspect the SSH listener and host firewall. I would retry from the original client after the smallest justified change and record the result.

**What earns credit:** You named a specific path, identified evidence that would change your diagnosis and avoided a broad access rule.

## Linux, DNS and EC2

### 1. A user opens an HTTPS site hosted on AWS. What happens first?

*Reported theme · S3*

The browser looks for a cached address, then asks a resolver. On a cache miss the resolver follows DNS delegation. For HTTPS over TCP, the client connects, negotiates TLS and sends HTTP. An ALB can then choose a healthy backend. HTTP/3 uses QUIC instead.

**Follow-up:** Separate DNS time from TLS time with curl timing fields.

### 2. The site works on mobile data but fails on office Wi-Fi. What do you compare?

*Reported theme · S6*

I compare the same hostname, record type and timestamp from both networks. I check resolver responses, IPv4 versus IPv6, proxy settings and certificate errors. An office-only failure makes split DNS or filtering plausible, but I would collect evidence before changing anything.

**Follow-up:** Explain why a successful ping does not prove HTTPS works.

### 3. When does DNS use TCP as well as UDP?

*Reported theme · S6*

Ordinary DNS commonly starts on UDP 53. A truncated reply can trigger TCP 53. If only larger responses fail, I compare a normal lookup with dig +tcp from an approved client and check the network policy for both transports.

**Follow-up:** What would a timeout versus NXDOMAIN tell you?

### 4. An authoritative server returns the new address but users see the old address. Why?

*Practice scenario*

I verify that the parent delegates to the servers I queried. If every delegated server agrees, I compare the remaining TTL at affected resolvers. A cache may retain the previous value until its original TTL expires.

**Follow-up:** Why does lowering TTL after migration fail to clear old caches?

### 5. A Linux EC2 host times out over SSH. Where do you start?

*Discussion theme · S4*

I verify the intended host, instance state, status checks and access path. For a public connection I check the current public address, internet gateway route, source IP rule and return traffic. For a private host I check the approved VPN, jump host or Systems Manager path.

**Follow-up:** How would your diagnosis change for Permission denied (publickey)?

### 6. The key is rejected immediately. Is this still a routing issue?

*Practice scenario*

An SSH authentication response means the connection reached an SSH service. I verify host identity, AMI login name, selected key and local file permissions. With approved alternate access I check authentication logs and authorized_keys ownership.

**Follow-up:** Why avoid opening TCP 22 to the whole internet?

### 7. Linux load is high but CPU usage is low. How can that happen?

*Practice scenario*

Linux load includes runnable tasks and tasks in uninterruptible sleep. I compare vmstat 1 5, blocked tasks, disk latency and kernel logs. A slow volume or stalled NFS mount can increase load while CPUs remain idle.

**Follow-up:** What result would point you toward EBS rather than CPU?

### 8. A process was killed even though the instance later showed free RAM. Why?

*Practice scenario*

I check the kernel journal for an OOM event at the incident time, then review cgroup memory limits and process history. Memory can become free after the offending process exits. A container can also reach its own limit before the host is full.

**Follow-up:** Which measurements would you collect next time?

### 9. Why can virtual memory help even without swap?

*Reported theme · S5*

It provides per-process address spaces, protection and demand paging. Clean file-backed pages can be dropped and read again. Without swap, anonymous memory has fewer eviction options, so pressure can still cause OOM kills.

**Follow-up:** Why is a large virtual size different from resident memory?

### 10. EC2 passes status checks but users get connection refused. What next?

*Practice scenario*

I verify the destination port and compare a request from the host with one from the application network. On the host I inspect ss -lntp, service state and the journal. A process listening only on loopback cannot accept requests addressed to its private IP.

**Follow-up:** What does a refusal tell you that a timeout does not?

**Technical references** [EC2 connection diagnosis](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/TroubleshootingInstancesConnecting.html) · [DNS changes](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/troubleshooting-new-dns-settings-not-in-effect.html) · [EBS expansion](https://docs.aws.amazon.com/ebs/latest/userguide/recognize-expanded-volume-linux.html)

## VPC, load balancing and scaling

### 11. How would you describe a VPC without listing every AWS feature?

*Reported theme · S1*

I start with the address range, the subnets in each zone and their route tables. I then trace one request through gateways, interface security groups and subnet ACLs. I add endpoints, DNS and flow logs where needed. There is no fixed component count.

**Follow-up:** Sketch the inbound and return paths separately.

### 12. Design a two-zone web application from scratch?

*Reported theme · S2*

I would place an internet-facing ALB in public subnets across two zones, application servers in private subnets and a private database in a DB subnet group. Only the ALB reaches the app port and only the app reaches the database port. I size capacity from a load test and define a recovery target.

**Follow-up:** Which dependencies still fail if one zone disappears?

### 13. A private instance resolves names but cannot download updates. How do you isolate the fault?

*Practice scenario*

DNS resolution can work through the VPC resolver without internet access. For a zonal public NAT design I trace the private default route to the NAT, then the NAT subnet route to the internet gateway. I check NAT state, egress rules and ACL return ports.

**Follow-up:** How could you access S3 without sending traffic through NAT?

### 14. Why does the security group allow a connection while the network ACL breaks it?

*Practice scenario*

Security groups track permitted connections. ACLs evaluate subnet traffic in each direction by rule number. I check the destination service port and the client's return port range. I confirm the actual subnet association before editing rules.

**Follow-up:** Why might one subnet work while another fails?

### 15. Can an ALB serve one EC2 target?

*Reported theme · S1*

Yes. A standard regional ALB can forward to a single healthy target while spanning subnets in at least two zones. It can still terminate TLS and apply listener rules. One target leaves a single point of application failure and the ALB still costs money.

**Follow-up:** How would you add resilience while keeping the same DNS name?

### 16. When would you choose an NLB over an ALB?

*Reported theme · S2*

I choose ALB for HTTP routing based on host names or paths. I consider NLB for transport-level traffic such as TCP or UDP, or when clients require fixed front-end addresses. I clarify TLS handling and client address requirements first.

**Follow-up:** Which fits two APIs sharing one hostname under different paths?

### 17. A target passes a local curl but fails ALB health checks. Why?

*Practice scenario*

I compare the configured path, matcher, port, protocol and timeout with the actual service. I verify the app listens on the private interface and the target permits traffic from the ALB group. Virtual-host rules can return a different status to the health checker.

**Follow-up:** If every registered target is unhealthy, why might requests still arrive?

### 18. How do you distinguish ALB 502, 503 and 504 responses?

*Practice scenario*

I first separate load balancer errors from target-generated responses in logs. For an ALB-generated 502 I inspect resets or malformed responses. For 503 I check registration and usable targets. For 504 I check backend connection and response timing.

**Follow-up:** Which log fields distinguish the ALB status from the target status?

### 19. An instance was terminated and another appeared. Did the group scale out?

*Practice scenario*

I compare desired capacity before and after the event and inspect scaling activity. If desired stayed at two and a new instance replaced a lost one, that is replacement. Scaling out raises the capacity target.

**Follow-up:** How would you safely reduce the fleet to one?

### 20. CPU target tracking is configured but a zero-instance fleet stays empty. Why?

*Practice scenario*

With no instances there is no CPU utilization series to drive a CPU policy. I use a minimum of one for CPU-based scaling or design a demand signal that remains meaningful at zero. I check the policy, metric availability, warmup and maximum size.

**Follow-up:** What makes backlog per worker more useful than total queue length?

**Technical references** [VPC controls](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Security.html) · [NAT](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html) · [ALB errors](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-troubleshooting.html) · [Target health](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-health-checks.html) · [Target tracking](https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-scaling-target-tracking.html)

## IAM, S3 and delivery

### 21. An EC2 app gets S3 AccessDenied. What is your first check?

*Discussion theme · S4*

I identify the caller in the application's credential context, then capture the exact API action, resource ARN and request ID. A shell may use a different profile from the service. I check identity and bucket policies, explicit denies, endpoint policy and KMS if relevant.

**Follow-up:** Why might the CLI work while the service fails?

### 22. A role can list a bucket but cannot download an object. Why?

*Discussion theme · S4*

ListBucket applies to the bucket ARN. GetObject applies to the object ARN including its key prefix. I check the exact key, case, allowed prefix and encryption key access. I avoid adding broad S3 permissions.

**Follow-up:** What permission changes when fetching a specific version?

### 23. Can a missing S3 object return 403?

*Practice scenario*

Yes. Without permission to list the bucket, a request for a missing key can return 403 instead of 404. I verify the exact key through an authorized inventory or bucket owner before expanding permissions.

**Follow-up:** Why is a 403 alone insufficient evidence of a policy defect?

### 24. An allow exists but a request is denied. How do you explain that?

*Discussion theme · S4*

An applicable explicit deny takes precedence. I check the active principal, resource policies, role session policies, permission boundaries, organization controls and conditions. An allow in one policy alone does not establish effective access.

**Follow-up:** Does an organization SCP grant permissions by itself?

### 25. How should a CI job access AWS without long-lived keys?

*Practice scenario*

I use short-lived role credentials. With a supported CI identity provider, I restrict OIDC trust to the expected issuer, audience and repository or environment. I grant only the deployment actions needed and separate approval for production.

**Follow-up:** How would you prevent a pull request from assuming a production role?

### 26. What is the difference between a trust policy and a permissions policy?

*Practice scenario*

A role trust policy defines who can assume the role and under what conditions. Permissions policies define actions the role session may perform subject to other controls. I first distinguish a failure to assume the role from an API denial after assumption.

**Follow-up:** Which event would you inspect for a failed role assumption?

### 27. An object was accidentally deleted in a versioned bucket. How do you recover it?

*Practice scenario*

I list versions and delete markers for the exact key. If the latest entry is a delete marker, I can restore visibility by removing that specific marker with approval, or copy a verified older version to a new current version. I verify content before reopening access.

**Follow-up:** What if the required version was permanently deleted?

### 28. S3 should be private but viewers should download through CloudFront. How?

*Practice scenario*

I use a regular S3 origin with Origin Access Control and signed origin requests. I restrict the bucket grant to the intended distribution and keep public access blocked. I test that direct unsigned S3 access fails and the CloudFront URL returns the correct body.

**Follow-up:** Does private origin access also restrict who may view the distribution?

### 29. CloudFront still serves the previous release. What should you inspect?

*Practice scenario*

I compare the requested path, cache key, edge response headers and content at the origin. For static releases I use versioned asset names. For an urgent fix I consider a narrow invalidation and verify from the affected client.

**Follow-up:** Why might two users see different versions at the same time?

### 30. A teammate committed an AWS access key. What is your response?

*Practice scenario*

I report it through the security process, coordinate immediate containment of the exposed credential and check for unauthorized activity. I replace dependent access with scoped temporary credentials, remove exposed material from approved locations and verify recovery. Deleting one Git commit alone leaves the credential usable.

**Follow-up:** What activity history and time window would you preserve?

**Technical references** [Policy evaluation](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html) · [IAM practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html) · [S3 403](https://docs.aws.amazon.com/AmazonS3/latest/userguide/troubleshoot-403-errors.html) · [Versioning](https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html) · [CloudFront OAC](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)

## Storage, databases and recovery

### 31. How would you choose between EBS, EFS and S3?

*Practice scenario*

I use EBS for block storage attached to compute, EFS for a shared Linux filesystem and S3 for object access through an API. I ask about file locking, durability, request patterns and restore requirements before choosing.

**Follow-up:** Where would you store user uploads shared by two web servers?

### 32. An EBS volume grew but df still reports the old size. Why?

*Practice scenario*

I compare lsblk, findmnt and df -hT. I trace the partition and any LVM layers before growing the filesystem. For XFS I grow the verified mount point, and for ext4 I use the filesystem device. I take a recovery snapshot first.

**Follow-up:** When is a partition resize unnecessary?

### 33. A server reports disk full even though bytes are available. What else fills up?

*Practice scenario*

I check df -i for exhausted inodes, quotas and whether the application is writing to the expected mount. If df and du disagree, I check open deleted files with lsof +L1 and confirm the owning process before any restart.

**Follow-up:** Why might deleting an active log fail to release space?

### 34. Can you attach an EBS volume to EC2 in another zone?

*Practice scenario*

The instance and volume must share a zone. I take a consistent snapshot and create a volume in the target zone. I identify it before mounting, never format a restore, and validate known files.

**Follow-up:** What problem can duplicate filesystem UUIDs cause?

### 35. Two hosts see different files under the same EFS path. What do you verify?

*Practice scenario*

I inspect findmnt on both machines. One may be writing to an ordinary local directory after a failed mount. I compare filesystem IDs, access points and paths before testing a harmless marker file.

**Follow-up:** How do you distinguish an NFS timeout from a POSIX access denial?

### 36. A private RDS endpoint times out from EC2. What is your sequence?

*Practice scenario*

I check endpoint resolution from the application host, RDS status and the configured port. I verify the database security group allows the client group, then check routing, ACLs and client egress. A password error means the investigation has reached a different layer.

**Follow-up:** Why avoid making the database public for troubleshooting?

### 37. Will a traditional RDS Multi-AZ standby handle reporting queries?

*Practice scenario*

A traditional Multi-AZ DB instance standby supports failover and does not serve reads. I evaluate read replicas for reporting and account for lag. A Multi-AZ DB cluster is a different deployment with readable instances.

**Follow-up:** Where should a user read immediately after updating a record?

### 38. How would you prove an RDS snapshot works?

*Practice scenario*

I commit a test row, complete the snapshot and then insert a second row. I restore to a new private instance and verify the original has both rows while the restore has only the first. I record elapsed time and a successful application query.

**Follow-up:** Why verify the endpoint before trusting the result?

### 39. A table was dropped at noon. Is a standby enough?

*Practice scenario*

The destructive change can replicate to a standby. I confirm the time and available restore window, recover to a separate instance before the error, validate the table and reconcile legitimate later writes before approved recovery.

**Follow-up:** How would you avoid overwriting valid orders placed after noon?

### 40. Explain RPO and RTO with a concrete example?

*Practice scenario*

An RPO of 15 minutes permits at most 15 minutes of data loss. An RTO of one hour targets restored service within an hour. I measure the recovered transaction timestamp and the time until a user-facing test succeeds.

**Follow-up:** A restore takes 35 minutes but loses two hours of writes. Which objective failed?

**Technical references** [Linux resize](https://docs.aws.amazon.com/ebs/latest/userguide/recognize-expanded-volume-linux.html) · [EFS networking](https://docs.aws.amazon.com/efs/latest/ug/network-access.html) · [RDS restore](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_RestoreFromSnapshot.html) · [Multi-AZ](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZSingleStandby.html) · [Recovery objectives](https://docs.aws.amazon.com/wellarchitected/latest/reliability-pillar/disaster-recovery-dr-objectives.html)

## Containers, serverless and queues

### 41. What should you explain while writing a Dockerfile for AWS?

*Reported theme · S1*

I describe the base image, dependencies, non-root runtime, startup command and listening port. I keep credentials out of image layers, build a versioned image and test its HTTP response before pushing to ECR.

**Follow-up:** Why does EXPOSE alone not publish a host port?

### 42. ECS cannot pull a private ECR image. Where do you look?

*Practice scenario*

I read the stopped reason and check image URI, Region, tag or digest and architecture. For Fargate I verify execution-role permissions and HTTPS connectivity to ECR and the S3 layer storage path.

**Follow-up:** Why might an application task role change have no effect?

### 43. What separates an ECS task role from an execution role?

*Practice scenario*

The execution role supports startup tasks like pulling ECR images and publishing logs. Application code uses the task role for calls such as reading an S3 object. I separate them to keep runtime permissions narrow.

**Follow-up:** Which role needs permission to read a secret injected at task startup by ECS?

### 44. An EKS pod remains Pending. What evidence do you collect?

*Practice scenario*

I use kubectl describe pod in the confirmed context and namespace, then inspect scheduler events. I compare resource requests with allocatable capacity, node selectors, taints and volume zone requirements. I change only the constraint supported by evidence.

**Follow-up:** Why can a cluster with low CPU utilization still fail to schedule a pod?

### 45. A rollout is stuck with Running pods but no traffic. Why?

*Practice scenario*

I check readiness, Service selectors, EndpointSlices and target ports. A process can run while its readiness probe fails. I compare the probe path and port with the actual application and inspect rollout history before an approved rollback.

**Follow-up:** What would a failed liveness probe do instead?

### 46. A Lambda function lost internet access after VPC attachment. Why?

*Practice scenario*

A VPC-connected Lambda does not obtain a public IP simply by selecting a public subnet. For IPv4 internet access I check private routes through a NAT path and security group egress. For AWS service access I consider supported VPC endpoints.

**Follow-up:** Why might DNS resolution succeed even when HTTPS fails?

### 47. When should you combine SNS and SQS?

*Practice scenario*

If billing and audit both require every order, I subscribe a separate queue for each consumer to an SNS topic. The queues buffer independently. Two workers reading one queue generally compete for work instead.

**Follow-up:** What happens when billing is down but audit is healthy?

### 48. Why might an SQS message be processed twice?

*Practice scenario*

A worker may commit its result and fail before deletion, or visibility may expire mid-job. Standard queues can also redeliver. I use a durable business key and an atomic conditional write to make repeat processing safe.

**Follow-up:** What if two workers see the same key simultaneously?

### 49. One bad message causes valid records to repeat in Lambda. What would you change?

*Practice scenario*

By default a batch failure can return the whole batch for retry. I enable partial batch responses and return failed item identifiers correctly. I make processing idempotent and configure a dead-letter queue for repeated failures.

**Follow-up:** How would you preserve ordering for a FIFO message group?

### 50. A queue grows while CPU usage stays low. What do you measure?

*Practice scenario*

I compare oldest message age, visible backlog, in-flight messages, successful deletes and downstream latency. Workers may be waiting on a database or hitting a concurrency limit. I verify downstream capacity before scaling.

**Follow-up:** Why could adding workers make a database incident worse?

**Technical references** [ECS stopped tasks](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/stopped-task-errors.html) · [EKS troubleshooting](https://docs.aws.amazon.com/eks/latest/userguide/troubleshooting.html) · [Lambda networking](https://docs.aws.amazon.com/lambda/latest/dg/configuration-vpc-internet.html) · [Lambda with SQS](https://docs.aws.amazon.com/lambda/latest/dg/with-sqs.html) · [Visibility timeout](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html)

## Monitoring, architecture and interview stories

### 51. How would you explain CloudWatch using your monitoring experience?

*Reported theme · S1*

I would connect a user symptom to a graph and an action. For a slow site I inspect request rate, latency, error rate and instance health over the same UTC interval. I add guest memory or filesystem metrics through an agent when needed.

**Follow-up:** Which alarm should wake someone at night and why?

### 52. A CPU alarm requires two of three points above 70%. The values are 74, 66 and 78. What happens?

*Practice scenario*

With three complete periods, two breach the threshold, so the alarm condition is met. I also verify the statistic, period and missing-data setting before explaining a real transition.

**Follow-up:** If no email arrived, what would you inspect in alarm history and SNS?

### 53. Who changed a security group yesterday?

*Practice scenario*

I search regional CloudTrail Event history for the relevant management event and group ID. I inspect the session identity, timestamp, request and error fields. If Config was recording, I compare the configuration changes and verify the current rule.

**Follow-up:** Does a failed API request prove a configuration change?

### 54. A deployment failed after Terraform succeeded. Where do you start?

*Practice scenario*

I distinguish infrastructure completion from application readiness. I compare the applied resources with service events, image digest, startup logs, connectivity and health checks. I restore the known working release if the impact and rollback plan justify it.

**Follow-up:** What evidence would you require before running apply again?

### 55. Explain Terraform init, validate, plan and apply in a Jenkins workflow?

*Reported theme · S1*

Init prepares providers, modules and the backend. Validate checks configuration consistency. Plan previews proposed changes against state and providers. After review I apply the approved saved plan and verify service health. I protect state and plans as sensitive data.

**Follow-up:** Why avoid automatically applying a fresh, unreviewed plan?

### 56. An AWS bill rises after a staging environment is stopped. What remains?

*Practice scenario*

I group cost by service and Region, then check EBS, snapshots, public IPv4, NAT gateways, load balancers and database storage. I verify ownership and dependencies before removing anything and check later billing data for the effect.

**Follow-up:** Why is a budget notification not a spending cap?

### 57. How do you size a new application without production metrics?

*Reported theme · S2*

I ask for expected request rates, payloads, latency targets and failure tolerance. I start with a measured baseline, run a representative load test, identify the bottleneck and check how much headroom remains after losing one zone.

**Follow-up:** Which metric would make you resize the database first?

### 58. What do you tell a customer when you do not yet know the cause?

*Reported theme · S7*

I confirm the affected scope and start time, state what I have verified and explain the next diagnostic step. I give a realistic update time, escalate with evidence when needed and avoid guessing at a recovery time.

**Follow-up:** Give a 20-second status update for a DNS outage.

### 59. Tell me about a difficult incident you handled?

*Reported theme · S7*

Use one real incident. For a DNS timeout, describe who was affected, your responsibility, how you compared resolver and authoritative responses, what you personally changed and how you verified recovery. Use only outcomes you can substantiate.

**Follow-up:** What alternative cause did you rule out and how?

### 60. How do you explain moving from Linux administration to DevOps?

*Practice scenario*

I work in Linux administration and have practical experience with DNS, networking and monitoring. I am building on that by automating deployment checks and practicing AWS recovery. I would demonstrate one completed lab, explain a failure and show how I verified the fix. Keep uncompleted work in the future tense.

**Follow-up:** Which part did you operate at work and which part did you practice in a lab?

**Technical references** [CloudWatch alarms](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html) · [CloudTrail history](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/view-cloudtrail-events.html) · [Recovery planning](https://docs.aws.amazon.com/wellarchitected/latest/reliability-pillar/disaster-recovery-dr-objectives.html) · [Identity practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)

## Additional technical references

- [ECS execution role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_execution_IAM_role.html)
- [ECS task role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task-iam-roles.html)
- [Kubernetes Service troubleshooting](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
- [Terraform workflow](https://developer.hashicorp.com/terraform/cli/run)
- [SNS fan-out to SQS](https://docs.aws.amazon.com/sns/latest/dg/sns-sqs-as-subscriber.html)
- [CloudWatch agent](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Install-CloudWatch-Agent.html)
