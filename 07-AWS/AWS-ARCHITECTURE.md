# AWS architecture for DevOps

## 01   Design review  /  a two-zone web application
Start with a requirement. Staff need to create and retrieve issues during a single-zone outage. Assume a public HTTPS entry point, private application instances and no direct public database access. The following is a design exercise, not a deployed environment.
```mermaid
flowchart TD
 C[Client] -->|HTTPS| L[Load balancer]
 L --> A[FastAPI in AZ A]
 L --> B[FastAPI in AZ B]
 A --> D[RDS PostgreSQL]
 B --> D
```

### Trace one write
Route 53 answers the client's DNS query. The client negotiates TLS with the ALB using a matching certificate. A listener rule chooses a target group and a healthy instance. FastAPI validates the request, commits a database transaction and returns the new ID. Record a request ID across logs so you can follow one failure.

### Apply the six Well-Architected pillars
Operational excellence. Automate deployment, document rollback and rehearse a failed release. Security. Authenticate users, minimize permissions and protect credentials. Reliability. Test a lost target and database failover.
Performance efficiency. Measure p95 latency and database saturation before resizing. Cost optimization. Review idle capacity, NAT traffic and retention. Sustainability. Reduce unnecessary processing and unused resources.

### Test the design
Write an issue, drain one target in an isolated test environment and read the same ID through the remaining target. Check latency under reduced capacity. If a local file or login session disappears, move the state out of that instance. A single successful read cannot prove full capacity during an outage.


## 02   VPC lab  /  draw the route before testing
Use this plan for an isolated training VPC. Local emulators may model API objects without forwarding actual packets. The CLI below only reads inventory. Provisioning NAT gateways, public addresses and other live resources can incur charges.

### Subnets and explicit associations
```text
VPC 10.20.0.0/16       Zone A           Zone B           Route table
Public ALB and NAT     10.20.1.0/24     10.20.2.0/24     public
Private app            10.20.11.0/24    10.20.12.0/24    app-a or app-b
Isolated database      10.20.21.0/24    10.20.22.0/24    database
```
1. Retain local VPC routes. Attach an internet gateway (IGW). Associate both public subnets with a table whose 0.0.0.0/0 route targets the IGW.
2. For zonal IPv4 egress, place one public NAT gateway with an Elastic IP in each public subnet. Route each app subnet's default traffic to its same-zone NAT. A shared zonal gateway saves cost but creates a shared dependency.
3. Leave the database subnets without an internet default route. Verify actual associations. Subnets without explicit associations use the VPC main route table.
4. Allow client HTTPS to the ALB, ALB to app on 8000 and app to database on 5432. Verify outbound rules and stateless ACL return paths. Use an approved management channel instead of exposing SSH.

### Floci inventory
Run inside the section 6 subshell in AWS-FOUNDATIONS.md, after defining local_aws and before the closing parenthesis. Use only if your Floci version supports these EC2 APIs.
```bash
local_aws ec2 describe-vpcs --query 'Vpcs[].[VpcId,CidrBlock]'
local_aws ec2 describe-subnets --query 'Subnets[].[SubnetId,CidrBlock,VpcId]'
local_aws ec2 describe-route-tables --query 'RouteTables[].Associations'
local_aws ec2 describe-route-tables --query 'RouteTables[].Routes'
```
Match subnet IDs to tables and destinations. Empty inventory is valid on a fresh emulator. An unsupported operation is a coverage gap, not proof that AWS rejected the design.


## 03   Hybrid networks  /  Direct Connect and VPN

### Office to AWS
AWS Direct Connect provides dedicated or hosted connectivity into AWS. A virtual interface (VIF) uses VLAN tagging and BGP to exchange routes. A private VIF reaches private VPC resources through an appropriate gateway. A public VIF reaches public AWS service prefixes. A transit VIF connects through a Direct Connect gateway to Transit Gateway.
```mermaid
flowchart TD
 O[Office] --> D[Direct Connect] --> A[AWS private network]
 O --> V[Backup VPN] --> A
```

### Design for a lost circuit
Use independent paths and check the last mile, router, provider, power and Direct Connect location. A Site-to-Site VPN over the internet can provide a backup. Configure and test both VPN tunnels. Direct Connect does not encrypt traffic by default. Evaluate IPsec, supported MACsec links and application TLS as appropriate.

### Walk through a failure
A branch can reach the internet but loses the private app. First verify the branch route for 10.20.0.0/16. Then check circuit state, VLAN, BGP session, received routes, advertised office prefix, gateway attachments and the VPC return route. Check for overlapping networks or a more specific route winning unexpectedly.
```bash
ip route get 10.20.11.10
ip -s link
```
These commands show the Linux host's selected next hop and interface counters. They cannot establish the state of the provider circuit. Compare with authorized router telemetry and AWS metrics. If small requests work but large transfers stall after VPN failover, investigate path MTU.

### Choose the connection
VPC peering joins two VPCs without transitive routing. A Transit Gateway can route between many attached networks using separate route tables. PrivateLink exposes a service privately without broadly joining the two address spaces. Choose based on who needs to initiate which connections.


## 04   EC2 role to S3  /  two independent checks

### Requirement
A private EC2 worker must read reports/101.txt without static keys or general internet access. Separate the network question from the authorization question.

### Network path
Create a same-Region S3 gateway endpoint in the design. Associate the route tables used by the worker subnets. The S3 prefix-list route is more specific than the default route. Verify DNS resolution and outbound HTTPS. Review endpoint policy restrictions. A gateway endpoint is not a general transit path for office clients over Direct Connect.

### Identity path
Use an EC2 role with a trust policy for ec2.amazonaws.com and sts:AssumeRole. Attach it through an instance profile. The SDK obtains temporary credentials. Start with the object-read example in the foundations lesson. Check the bucket policy, applicable SCPs, permissions boundary and any KMS key policy. For SSE-KMS reads the caller also needs appropriate decryption access.

### Predict outcomes before testing
Assume only the foundations example grant and no other allows. Reading reports/101.txt should succeed if the object exists. Reading private/101.txt, uploading an object and listing the bucket should fail. If listing reports is required, add s3:ListBucket on the bucket ARN with an appropriate s3:prefix condition.

### Diagnostic order
A timeout suggests checking DNS, endpoint association, routing and egress. An HTTP 403 means an HTTP responder was reached. Check the caller, exact key, endpoint and service policies. A missing object can also appear as 403 when the caller lacks listing permission. Never open public bucket access as a diagnostic shortcut.

### What Floci teaches
Use the local S3 script to practise key names, prefixes and round-trip validation. Its dummy credentials do not test real EC2 instance metadata, VPC routing, KMS integration or production IAM enforcement.


## 05   Route 53, health checks and recovery

### Route requests deliberately
Simple routing suits a straightforward record. Weighted records split DNS answers by relative weight, useful for gradual changes. Latency routing selects among configured AWS Regions using latency estimates. Failover routing pairs primary and secondary records. DNS caching means request percentages and switch times can differ from the policy.

### Three health signals
An ALB target check asks whether a specific backend should receive traffic. A Route 53 alias with Evaluate Target Health can inherit supported AWS target health. A separate Route 53 endpoint check probes a reachable endpoint from external health checkers. For private-only endpoints consider a suitable CloudWatch metric and alarm-based check.

### Active-passive exercise
Imagine a Mumbai primary and Hyderabad standby. Before changing DNS, verify certificates, application versions, secrets, data replication and write ownership. Use failover records and test the standby directly. Measure actual recovery from the client's network. Old DNS answers and persistent connections can keep sending users to the previous location.
```bash
name=example.com
dig +noall +answer "$name" A
curl -sS -o /dev/null -w 'HTTP %{http_code} in %{time_total}s\n' \
  --max-time 8 "https://$name/"
```
These optional public checks use an example domain outside Floci. Substitute your own authorized endpoint to test a deployment. Record the TTL, answer, HTTP code and latency. A DNS answer alone cannot establish database readiness.

### Data recovery
Backups restore historical state. Multi-AZ deployment can provide database failover. Read replicas can offload reads and can lag. Select backup and restore, pilot light, warm standby or active-active based on recovery targets, complexity and cost. Before failback reconcile writes and verify that only the intended primary accepts them.


## 06   AWS Organizations and Region restrictions

### Scenario
Development teams should use Mumbai and Hyderabad. A security team manages shared controls. Separate production, development, security and log archive accounts. Group related accounts into organizational units (OUs). Use federation and IAM Identity Center permission sets for workforce access.

### How a service control policy works
An SCP limits the maximum permissions available to affected member-account principals. It grants no permissions. An applicable explicit deny overrides an IAM allow. Consider policies at the root, parent OUs and account. SCPs do not restrict the management account or service-linked roles.

### Design a Region control on paper
Evaluate aws:RequestedRegion against ap-south-1 and ap-south-2. A deny outside the list must account for required global operations and dependencies. The condition checks the requested endpoint Region. A permitted request can still have cross-Region effects. A Region rule alone cannot certify data residency.

### Test matrix for a sandbox OU
1. Mumbai EC2 request with an identity allow. Expect the Region check to pass. Other controls can still deny the call.
2. Singapore EC2 request with an identity allow. Expect the proposed deny to block the call.
3. Hyderabad request without an applicable allow. Expect denial even inside the approved list.
4. Required global IAM operation. Validate the reviewed exception and ordinary IAM permissions separately.

### Safe rollout
Inventory existing workloads, backup destinations and global APIs. Review AWS's Region-deny example, test in an isolated OU, preserve an authorized recovery path and monitor CloudTrail denials before expanding scope. If blocked, inspect inherited policies before editing the identity. Do not apply an untested deny to the organization root.


## 07   Delivery, monitoring and troubleshooting

### From Git to an available service
Run tests in CI, build one Docker image and scan it. Record its ECR digest and deploy the same artifact through environments. Use Terraform to review networking and identity changes before applying them. Keep credentials and sensitive state out of Git.
An ECS service maintains a desired number of tasks. A task definition describes images, ports and resources. The task execution role helps ECS pull images and deliver logs. The task role gives application code its AWS permissions. On EKS, use Kubernetes Deployments and Services with workload-specific AWS identity.

### Choose the right integration
SQS buffers work for consumers. Use bounded retries, idempotent processing and a dead-letter queue for repeated failures. SNS distributes notifications to subscribers. EventBridge routes matching events. Lambda can handle small event-driven tasks. For example, an S3 upload can trigger report processing.

### Incident drill
After a deployment, the load balancer returns 503. Check registered targets, listener rules and target health reasons. If the app is unreachable, compare the configured port with Docker's published port. If targets are reachable but unhealthy, inspect the probe path, startup time and logs.
If requests are slow, compare ALB target response time, EC2 CPU, memory collected by an agent, database connections and queue age. Correlate with deployment timestamps and CloudTrail management changes. VPC Flow Logs can help identify rejected network flows without revealing application payloads.

### Exit criteria
Confirm a successful create and retrieve through the public route, steady target health, normal latency and no unexpected error increase. Record what changed and how recovery was proven. Review forgotten EBS volumes, snapshots, load balancers, NAT gateways, public IPs and log retention after a live lab.


## 08   Architecture interviews  /  network design

### 1. Which route wins for same-Region S3?
An associated gateway endpoint's more specific prefix-list route normally wins over the IPv4 default route to NAT.

### 2. Why does a private subnet still have internet egress?
An outbound connection can use a public NAT gateway. The instance needs no public IPv4 address for that path.

### 3. What if a subnet lacks explicit association?
It uses the VPC main route table. Inspect that table before concluding the subnet is isolated.

### 4. What if the NAT zone fails?
Workloads using that zonal NAT can lose egress. Use a same-zone path per AZ and test required service endpoints.

### 5. Why can one VPC peer fail to reach another peer?
Peering is non-transitive. Design a direct connection or appropriate transit routing.

### 6. Does Direct Connect provide encryption automatically?
No. Choose suitable encryption for the link and the application based on the required protection.

### 7. Why can BGP be established while the app fails?
The expected prefix might be filtered, its return route missing or transport blocked. Verify both directions.

### 8. How do you test a backup VPN?
In an approved exercise, verify alternate prefixes, observe path changes, measure packet loss and validate application requests.

### 9. Why did a DNS weight of 10 percent yield different traffic?
Resolvers cache answers and clients reuse connections. DNS weights affect selections, not individual HTTP requests.

### 10. Why can DNS failover leave users unable to write?
The standby database may still be read-only or behind. Coordinate promotion and write ownership with traffic changes.


## 09   Architecture interviews  /  operations

### 11. Can an SCP grant S3 access?
No. It sets a permission ceiling. The caller still needs an applicable allow.

### 12. Why can an administrator be denied in a member account?
An inherited SCP deny can override local administrator permissions. Review the full OU path.

### 13. Does a Region restriction guarantee data residency?
No. Endpoint Region and the locations affected by an operation can differ. Review replication and cross-Region actions.

### 14. Which role reads an S3 report in ECS?
The task role supplies application credentials. The execution role handles launch-related operations.

### 15. Why can an S3 read fail after adding an IAM allow?
An endpoint policy, bucket policy, organization restriction or KMS control can still block the request.

### 16. When would you prefer a queue?
When a consumer can process work asynchronously and must absorb bursts. Plan retries and duplicate handling.

### 17. Why can a read replica return stale data?
Replication can lag. Direct a read that requires the latest committed write to an appropriate consistent source.

### 18. Is a Multi-AZ standby a backup?
No. A mistaken write can propagate to the standby. Use tested point-in-time recovery or independent backups.

### 19. How can an instance be healthy but a target unhealthy?
Infrastructure status checks do not test the application's health URL. Inspect the target port, path and response.

### 20. Which evidence proves a successful rollback?
The approved digest is serving traffic, user transactions succeed, data is intact and error rates return to baseline.


## 10   Architecture workbook and source links

### Your design exercise
Draw the two-zone network from memory. Mark each route table, gateway, security group and port. Trace a client write, an S3 read and an office connection. For each path record what breaks if one AZ fails and what evidence confirms recovery.

### AWS Well-Architected Framework

https://docs.aws.amazon.com/wellarchitected/latest/framework/definitions.html

### VPC controls

https://docs.aws.amazon.com/vpc/latest/userguide/infrastructure-security.html

### S3 gateway endpoints

https://docs.aws.amazon.com/vpc/latest/privatelink/vpc-endpoints-s3.html

### Direct Connect encryption

https://docs.aws.amazon.com/directconnect/latest/UserGuide/encryption-in-transit.html

### Load balancer target groups

https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-target-groups.html

### Region deny example

https://docs.aws.amazon.com/controltower/latest/controlreference/primary-region-deny-policy.html

### Further reading

https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/

https://docs.aws.amazon.com/organizations/latest/userguide/

https://docs.aws.amazon.com/AmazonECS/latest/developerguide/
