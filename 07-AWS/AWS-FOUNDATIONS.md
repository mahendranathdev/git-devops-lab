# AWS foundations for DevOps

## 01   Cloud computing through a Linux admin's eyes
Your FastAPI issue tracker needs a Linux machine, a network path and a place to store issues. Amazon Web Services (AWS) lets you request those resources through a console, command line or API. Cloud computing means provisioning resources on demand and releasing them when the work is done.

### From the server room to AWS
On premises, your team supplies physical servers, power, networking and replacement hardware. With Amazon EC2 you choose a machine image and capacity. AWS operates the underlying infrastructure. You still manage the guest OS, Docker, application, access and recovery.

### Three levels of responsibility
IaaS gives you infrastructure. On EC2 you patch Linux and decide how Uvicorn starts. PaaS gives you an application platform. Elastic Beanstalk can handle provisioning and deployments while you maintain the code and platform choices. SaaS gives users a finished application, such as hosted email.

### Where does the workload live?
Public cloud uses provider infrastructure. Resources can still be private. A private cloud serves one organization. Hybrid cloud links environments such as an office network and AWS. Multi-cloud means using more than one cloud provider.

### What does it cost?
Compute time, allocated storage, requests and data transfer can all affect the bill. Stopping an EC2 instance can leave billable disks and other resources. For a future live lab, set budget alerts, review prices by Region and inventory leftovers. Alerts do not guarantee a spending cap.

### Study path
Read sections 2 to 5, then run the local Floci exercise in section 6. Use section 7 when something breaks. Explain the architecture in section 8 aloud before trying the 20 interview questions. No real AWS account is needed for this exercise.


## 02   Regions, zones and availability

### Start with the geography
A Region is a geographic area. Mumbai is ap-south-1 and Hyderabad is ap-south-2. An Availability Zone (AZ) is an isolated group of one or more data centres in a Region. Edge locations bring services such as CloudFront caching closer to viewers.
```mermaid
flowchart TD
 R[Mumbai Region] --> V[VPC]
 V --> A[Subnet in AZ A] --> X[EC2 instance A]
 V --> B[Subnet in AZ B] --> Y[EC2 instance B]
```

### Read the diagram
A virtual private cloud (VPC) spans a Region. Each subnet belongs to one AZ. Place two application instances in different zones to reduce the risk that a single zone failure takes down both. They can use the same application image.

### Choose a Region for an Indian customer
Start with data residency rules and required services. Compare measured latency from the customer's network, service availability and price. Mumbai is a reasonable candidate for a Mumbai user. Test the actual route before making the choice.

### Availability is a property of the whole path
Suppose the second app server is healthy but both servers must read a file on the failed first machine. Requests still fail. Move shared state to a resilient database, provide enough remaining capacity and test what happens when a target disappears.

### Recovery vocabulary
Recovery time objective (RTO) is the maximum acceptable restoration time. Recovery point objective (RPO) is the acceptable loss of recent changes, expressed as time. An hourly backup alone cannot reliably meet a five-minute RPO. Replication can also copy accidental deletes, so test separate backups.


## 03   IAM and shared responsibility

### Who made the request?
Authentication establishes identity. Authorization determines allowed actions. AWS Identity and Access Management (IAM) controls access. AWS Security Token Service (STS) provides temporary credentials and can identify the caller.

### User, group, role and policy
An IAM user is an identity in one account. A group lets several users inherit permissions. A role is assumed for a session. Its trust policy controls who can assume it. Its permissions policies describe allowed actions and resources. Other applicable controls can restrict the effective result.

### Example for your issue tracker
An EC2 workload only needs to read exports under reports/. Attach a role through an instance profile and let the SDK obtain temporary credentials. The following illustrative permissions policy grants one read action. It does not permit listing the bucket, uploading files or assuming the role.
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::example-study-bucket/reports/*"
  }]
}
```

### If access fails
Match the caller, action and exact resource. Listing keys requires s3:ListBucket on the bucket ARN. Reading a key needs s3:GetObject on the object ARN. Check explicit denies, organization controls and any encryption key requirements before changing permissions.

### Responsibility in practice
AWS protects the underlying infrastructure. You maintain guest software on EC2, control who can reach the service and protect data. Use MFA for human access, prefer federated sessions, keep root credentials out of daily work and never commit live access keys.


## 04   EC2, containers and storage

### Compute
An Amazon Machine Image (AMI) supplies the starting OS and disk configuration. An instance type determines resources such as CPU and memory. EC2 launches the virtual machine. Docker then uses an application image to start a container on the guest kernel.

### Select storage by the operation
EBS is block storage. Think of an attached disk for a filesystem or a database. A volume belongs to an AZ. Check the existing filesystem and mount before writing. A snapshot can seed a replacement volume in another AZ.
EFS is managed network file storage. Multiple Linux clients can mount it through NFS. Use it when an application needs shared filesystem access. Sharing a file does not make concurrent JSON updates transactional.
S3 is object storage. A bucket holds objects addressed by keys. In issues/101.txt the slash is part of the key. Use an API to upload or retrieve an object. Common uses include reports, build artifacts and backup copies.
RDS manages relational database engines. Use transactions for concurrent changes to issue records. Your team still owns schema design, database access, migration testing and recovery requirements.

### Choose a deployment method
ECR stores container images. ECS schedules container tasks. Fargate can supply compute for those tasks without your team operating EC2 hosts. EKS provides managed Kubernetes. Lambda runs functions in response to events, useful for a small handler after an S3 upload.

### Linux checks on a lab host
```bash
lsblk -f
df -hT
findmnt -T /
docker ps -a
```
Compare disk size, filesystem size and mount point. If a volume grew but df stayed unchanged, inspect partitions, LVM and filesystem layers. Confirm the device and recovery plan before any resize or format operation.


## 05   VPC networking and traffic flow

### Plan address space
Use 10.20.0.0/16 as a sample VPC. Reserve 10.20.1.0/24 and 10.20.2.0/24 for public subnets in two zones. Use 10.20.11.0/24 and 10.20.12.0/24 for private application subnets. Avoid overlap with office or VPN networks.

### Read the route table
A route chooses the next hop for a destination. A public subnet has a direct route to an internet gateway. For direct IPv4 internet access an instance also needs a public IPv4 address and permitted traffic. A private subnet can route IPv4 internet-bound connections through a public NAT gateway in a public subnet. NAT gateways can incur charges.

### Security groups and network ACLs
A security group is stateful and uses allow rules on associated interfaces. Replies to allowed traffic are tracked. A network ACL applies at the subnet boundary, evaluates numbered allow and deny rules in order and is stateless. Check both directions, including return ports.

### Example access design
An internet-facing Application Load Balancer (ALB) accepts HTTPS on 443 from intended clients. The application's security group accepts TCP 8000 from the ALB security group. A PostgreSQL database accepts TCP 5432 only from the application group. Keep the database private.

### Investigate a timeout
```bash
ss -ltn 'sport = :8000'
curl -i --max-time 5 http://127.0.0.1:8000/
docker ps --format '{{.Names}} {{.Ports}}'
```
These checks assume a lab host publishing port 8000. For the repository's Docker Day 1 defaults, use host port 18081. A response on loopback confirms only local reachability. Check the ALB target port, interface binding, security groups, routes and return path separately.


## 06   Local Floci lab  /  STS and S3

### Goal and prerequisites
Floci implements AWS-compatible APIs locally. Use a dedicated study instance with the AWS emulator published on 127.0.0.1:4566. Run from the repository root in Bash on the Floci host. You need AWS CLI v2, curl, Python 3 and cmp. No changes to aws configure are needed.
```bash
aws --version
curl --noproxy '*' -fsS http://127.0.0.1:4566/_floci/health
```
Check for cloud set to aws. A health response alone cannot verify an S3 operation. If your version lacks this field, the supplied script stops. Check the published port and installed version before continuing.

### First make two read-only calls
```bash
(
  unset AWS_SESSION_TOKEN AWS_PROFILE AWS_DEFAULT_PROFILE
  export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
  export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
  export AWS_PAGER="" NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
  local_aws() {
    aws --endpoint-url http://127.0.0.1:4566 --region us-east-1 "$@"
  }
  local_aws sts get-caller-identity
  local_aws s3api list-buckets --query 'Buckets[].Name'
)
```
The parentheses isolate the temporary settings. Expect an account, ARN and user ID, followed by bucket names or an empty list. The endpoint selects Floci. The Region is a request setting and does not move work to a physical US data centre.

### Run the full exercise
```bash
cat 07-AWS/floci-s3-lab.sh
bash 07-AWS/floci-s3-lab.sh
```
The script creates a unique bucket, uploads issues/101.txt, lists the key, downloads the object and compares the bytes with cmp. Look for PASS and the cleanup message. Existing study buckets are left alone. Section 9 includes the complete script for offline study.


## 07   Troubleshooting without losing evidence

### Connection refused on 4566
```bash
ss -ltn 'sport = :4566'
docker ps -a --format '{{.Names}} {{.Status}} {{.Ports}}'
```
Check that the AWS emulator is running and that the host publishes the expected port. Inside another container, 127.0.0.1 refers to that container. Run this lesson on the host. Never drop --endpoint-url as a workaround.

### Health returns HTML or the wrong cloud
A dashboard can answer HTTP successfully while the CLI needs the API port. Inspect the response and port mapping. A missing cloud field may indicate an older version. Do not reset emulator state to diagnose a port mismatch.

### The CLI lists the wrong buckets
Compare endpoint, Region and test access key with your previous session. Check persistence settings after container replacement. Do not assume data was deleted. The lab deliberately removes its own bucket after a successful run.

### AccessDenied or unexpected success
Check caller identity, requested action and resource. Compare local enforcement settings with the expected IAM policy. A successful local request cannot certify AWS authorization, regional failover, throughput or real billing. Use an approved isolated AWS account for those checks.

### NoSuchKey or comparison failure
Check capitalization, prefix and exact bucket printed by the script. List the keys through the same endpoint. If cmp fails, the script stops before deleting the remote test object. Its temporary local files are removed on exit. Inspect the printed bucket in Floci and remove only the lab key and its now-empty bucket.

### When the same symptom occurs in AWS
CloudWatch collects metrics and logs when configured. CloudTrail records supported API activity. Look for the deployment time, caller and resource, then correlate application errors. S3 object-level activity such as GetObject needs relevant data-event logging. Redact account and customer details before sharing evidence.


## 08   Design a cloud deployment for FastAPI

### Proposed architecture, separate from the local lab
```mermaid
flowchart TD
 C[Client] -->|HTTPS| L[Load balancer]
 L --> A[FastAPI in AZ A]
 L --> B[FastAPI in AZ B]
 A --> D[RDS PostgreSQL]
 B --> D
```
Route 53 resolves the service name to the load balancer. The client connects to the ALB over HTTPS. The ALB checks target health and forwards requests to healthy instances. An Auto Scaling group can adjust instance count and replace failed machines.

### What changes from Docker Day 1?
Your Compose lab maps host loopback to container port 8000. A separate load balancer cannot use the host's loopback binding. For an EC2 instance target, publish the chosen port on a reachable private interface and restrict it to the ALB security group. Keep Uvicorn listening on the container interfaces.
The current JSON store is local to a Docker volume. Two independent copies could return different issues. Before scaling out, migrate to transactional storage such as PostgreSQL on RDS. Use a tested migration and recovery plan. Select Multi-AZ database deployment if required by the availability target.

### Release and verify
Build one image, test it and record its digest in ECR. Deploy that image to the test environment. Check target health, GET /api/v1/issues, create a synthetic issue and retrieve it through a different replica. Confirm that it survives replacement.

### Production incident exercise
After a release, / returns 200 but issue creation returns 500. The process is alive. Correlate the failing request with application logs, database reachability, credentials and schema version. Check the previous image's compatibility before rollback. Confirm recovery with a write and read, then compare error rates.


## 09   Complete local exercise
Save this script as floci-s3-lab.sh if reading offline. Run it with Bash on the local Floci host. Every AWS CLI request uses a loopback endpoint and dummy credentials.
```bash
#!/usr/bin/env bash
set -euo pipefail

# Local Floci only. Use a disposable study instance on this host.
command -v aws >/dev/null || { echo "Install AWS CLI v2 first"; exit 1; }
endpoint=http://127.0.0.1:4566
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
curl -fsS --max-time 5 "$endpoint/_floci/health" | python3 -c '
import json, sys
info = json.load(sys.stdin)
if str(info.get("cloud", "")).lower() != "aws":
    sys.exit("Expected a Floci AWS health response. Check the endpoint/version.")
print("Floci AWS:", info.get("status"), info.get("version"))
'
unset AWS_SESSION_TOKEN AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SECURITY_TOKEN
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
local_aws() {
  aws --endpoint-url "$endpoint" --region us-east-1 "$@"
}
local_aws sts get-caller-identity
work=$(mktemp -d)
trap 'rm -f "$work/source" "$work/result"; rmdir "$work"' EXIT
bucket="devops-study-$(python3 -c 'import uuid; print(uuid.uuid4().hex)')"
echo "Lab bucket: $bucket"
printf 'issue=101 status=open\n' > "$work/source"
local_aws s3api create-bucket --bucket "$bucket"
local_aws s3api put-object --bucket "$bucket" --key issues/101.txt \
  --body "$work/source"
local_aws s3api list-objects-v2 --bucket "$bucket" --prefix issues/ \
  --query 'Contents[].Key'
local_aws s3api get-object --bucket "$bucket" --key issues/101.txt \
  "$work/result"
cmp "$work/source" "$work/result"
echo "PASS: downloaded bytes match"
local_aws s3api delete-object --bucket "$bucket" --key issues/101.txt
local_aws s3api delete-bucket --bucket "$bucket"
echo "Removed lab object and bucket"
```


## 10   Interview practice  /  fundamentals

### 1. What is AWS?
A cloud platform offering resources through APIs. For an issue tracker I can provision compute, private networking and managed storage independently.

### 2. How does cloud differ from on-premises?
I can request capacity on demand instead of procuring servers. I still plan availability, access and recurring costs.

### 3. What is elasticity?
Capacity grows and shrinks with demand. For example, add workers when a queue grows and remove them after it drains.

### 4. How does a Region differ from an AZ?
A Region is a geographic area containing multiple AZs. An AZ is a separate failure boundary inside one Region.

### 5. Why use multiple AZs?
A healthy zone can serve traffic during another zone's outage if capacity, routing and dependencies also survive.

### 6. Who patches Linux on EC2?
The customer manages the guest OS. AWS operates the underlying physical infrastructure.

### 7. Why choose an IAM role for EC2?
The SDK can obtain rotating temporary credentials instead of storing a long-lived access key in the image.

### 8. What does STS get-caller-identity prove?
It identifies the credentials in use at the selected endpoint. It does not prove permission to read a specific S3 key.

### 9. How does an AMI differ from a Docker image?
An AMI starts a VM with a guest OS. A Docker image packages user-space files and process defaults for a container.

### 10. How do you select EBS, EFS or S3?
Choose EBS for block storage, EFS for shared NFS access and S3 for objects retrieved by key.


## 11   Interview practice  /  incidents

### 11. Why can a public subnet instance be unreachable?
Check the address, gateway route, security group, ACL, OS firewall and application listener. A route alone does not open a port.

### 12. Why can replies fail through an ACL?
ACLs are stateless. An inbound request can pass while the outbound response to the client's ephemeral port is blocked.

### 13. How can a private instance fetch updates?
For IPv4 internet access, route through a public NAT gateway with an internet gateway path. Supported AWS services can use VPC endpoints.

### 14. Why does listing S3 fail when a download works?
ListBucket applies to the bucket. GetObject applies to a key. A narrowly scoped reader may know a key without permission to enumerate it.

### 15. Why does curl work locally but the ALB fails?
A loopback-only port is reachable on the host. Verify private interface binding, the target port, health path and security rules.

### 16. How do you investigate high latency?
Compare request timing, target latency, CPU, disk and database metrics in the same window. Locate the bottleneck before scaling.

### 17. Which service shows who changed a security group?
Check CloudTrail management events for the API call, principal, timestamp and resource. Use CloudWatch for the associated service impact.

### 18. Why might an issue disappear after scaling?
Separate local files can diverge. Compare responses by replica, then use shared transactional storage and retest concurrent writes.

### 19. What does a passing Floci test establish?
It shows that the tested API sequence worked locally. Validate IAM enforcement and infrastructure behaviour separately on AWS.

### 20. How would you prove a backup works?
Restore into an isolated environment, retrieve known records and measure recovery duration and data loss against RTO and RPO.


## 12   Revision checklist and references

### Explain without notes
Trace a request from DNS to the database. Name the ports, the two AZs and the data that must survive an instance replacement. Explain why a successful health check alone is insufficient.

### Practise on Floci
Run the identity and listing commands. Predict the bucket contents before and after the exercise. Explain which argument controls the endpoint, what cmp verifies and why the bucket disappears after success.

### Next lesson
Write a least-privilege IAM policy for reading one reports prefix. Explain the difference between listing and downloading. Document the expected allow and deny cases before testing in an authorized environment.

### AWS service overview

https://docs.aws.amazon.com/whitepapers/latest/aws-overview/

### Shared responsibility

https://aws.amazon.com/compliance/shared-responsibility-model/

### IAM roles

https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles.html

### VPC network controls

https://docs.aws.amazon.com/vpc/latest/userguide/infrastructure-security.html

### Floci CLI configuration

https://github.com/floci-io/floci/blob/main/docs/getting-started/aws-setup.md

### Floci health endpoint

https://github.com/floci-io/floci/blob/main/docs/configuration/endpoints.md
