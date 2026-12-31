# AWS console practice for DevOps

[Original EC2 incident](EC2-IAM-S3-LAB.md) · [AWS handbook](AWS-HANDBOOK.md) · [CLI reference](AWS-CLI.md)

**Start with the next unfinished task.** A private practice bucket and a root-level `test.txt` upload were reported. STS confirmed an EC2 role session. Account-wide S3 listing returned AccessDenied. A narrower policy was added later, but an SSH connection failure interrupted verification. The current instance state and object read result are unknown.

**Plan for one hour.** Spend 10 minutes checking your setup, 35 minutes doing one exercise, 10 minutes investigating a failure and 5 minutes explaining your result aloud. Save the combined deployment and recovery lab for Sunday.

## Before you start

- Use a personal sandbox with MFA and an authorized non-root identity. Keep real AWS and local Floci resources separate. All console paths below refer to AWS.
- In EC2, check your account, Region and instance filters. Inspect running and stopped instances. Reuse a suitable lab server. An empty list in one Region cannot prove an earlier server was terminated.
- Check Billing and Cost Management → Bills and Budgets. A budget alert can arrive after charges accrue. Review compute, public IPv4, storage and requests. Use a guided sandbox or paper design for expensive services.
- Keep the bucket private. Use dummy files only. Replace placeholders locally and keep account numbers, addresses, keys, screenshots and raw logs out of the public repository.

## Day 1 · IAM and STS

**Question:** Whose permissions does an application on EC2 use?

1. Open IAM → IAM users → your lab user → Groups. Open the group and examine Permissions. Identify which grants the user inherits.
2. Open IAM → Roles → your EC2 lab role. Under Trust relationships, locate the EC2 service principal `ec2.amazonaws.com` and `sts:AssumeRole`. Under Permissions, inspect the policy JSON. An `ec2:Describe*` statement grants no S3 access.
3. Find the existing inline policy before creating another. If absent, on a dedicated lab role choose Add permissions → Create inline policy → JSON. The following example assumes a general purpose bucket, SSE-S3 and one file at the bucket root. Replace both bucket placeholders. Review before saving as `LabReadOneFile`.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ListLabBucket",
      "Effect": "Allow",
      "Action": "s3:ListBucket",
      "Resource": "arn:aws:s3:::YOUR-BUCKET"
    },
    {
      "Sid": "ReadOneFile",
      "Effect": "Allow",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::YOUR-BUCKET/test.txt"
    }
  ]
}
```

This grants visibility into all key names in one bucket and reads of one current object. Omit the first statement if the workload only fetches a known key. Other policies can affect the final decision.

4. In the [IAM Policy Simulator](https://policysim.aws.amazon.com/), select the role. Test S3 GetObject and PutObject against the exact test object ARN. Expect a read allow and an implicit write deny with this policy alone. Investigate any unexpected allow. Simulation does not transfer data or establish the live result.

**Pass when** you can explain why changing a user's group policy would leave the instance role unchanged.

## Day 2 · VPC routing

1. Open VPC → Subnets. Select the instance subnet and inspect its associated route table. If no instance remains, use a lab subnet and draw the intended path.
2. For public IPv4 access, trace the default route to an attached internet gateway and check that the instance has a public IPv4 address. For private outbound traffic, draw a separate path via a NAT gateway. Avoid provisioning a NAT gateway for this exercise.
3. Compare stateful security group rules with stateless network ACL rules. Check both directions on the ACL, including return traffic. Explore an S3 gateway endpoint as an alternative for private S3 traffic.

**Pass when** you can point to the exact route table that controls the lab subnet and explain why a public IP alone is insufficient.

## Day 3 · EC2 and the failed SSH connection

1. Select the existing lab instance in EC2 → Instances. Confirm its AMI, current address, status checks and attached security groups. If the instance is gone, use a sandbox or a single budget-approved lab server. Choose Amazon Linux 2023 or Ubuntu, a compatible instance size and an approved key pair.
2. In the Security tab, check the IAM role. If absent, choose Actions → Security → Modify IAM role and select the intended instance profile. Avoid replacing an existing workload role.
3. Decide how you will connect. For the public IPv4 options below, inspect the SSH source on TCP 22. Open the linked security group ID → Inbound rules. If editing is unavailable, check your account permissions. Avoid changing a group shared with other servers.

| Connection | Source to check | Login |
|---|---|---|
| SSH from your laptop | Your current public IPv4 address with /32 | Matching private key and AMI username |
| EC2 Instance Connect in a browser using public IPv4 in Mumbai | AWS managed prefix list `com.amazonaws.ap-south-1.ec2-instance-connect` | EC2 Instance Connect installed, authorized caller and correct OS username |

Do not open SSH to the entire internet. A single /32 source is a plausible explanation for the browser failure. The exact cause remains unverified. If the network checks pass, check the caller's permission to send an SSH public key, the OS username, Instance Connect package and SSH service. The S3 role cannot repair an SSH connection.

4. Choose Connect → EC2 Instance Connect. Amazon Linux commonly uses `ec2-user` and Ubuntu uses `ubuntu`. A successful shell prompts you with the operating system user. Verify the AWS identity separately in Day 4.

## Day 4 · S3 recovery, EBS snapshots and EFS

### First exercise · Restore an earlier file in the console

[S3 versioning and file recovery · Console walkthrough, diagrams and 20 interview answers](S3-VERSIONING-AND-RECOVERY.md)

[S3 Lifecycle, storage classes and Glacier · Console lab, cost comparison and 20 interview answers](S3-LIFECYCLE-AND-GLACIER.md)

**No EC2 instance is needed.** Leave the original `test.txt` alone.

1. In S3 → General purpose buckets, open your existing private lab bucket. Under Objects verify the spelling and case of `test.txt`. Under Permissions confirm Block Public Access is on.
2. Open Properties → Bucket Versioning → Edit. If disabled, enable it only on a disposable lab bucket. After first enabling, wait 15 minutes before writes. Existing objects can show a null version ID. Once enabled, versioning can be suspended but the bucket cannot return to its original unversioned state.
3. Create a local file named `recovery.txt` containing `release 1`. Upload it directly under Objects. Edit the file to say `release 2` and upload it again under the same key.
4. Turn on **Show versions**. Confirm two distinct version IDs. Download the older version, open it and check for `release 1`.
5. Upload the downloaded contents again under the exact key `recovery.txt`. Verify that the current download says `release 1` and the other versions still exist. If a browser added a suffix like (1), rename the file before uploading.

**Pass when** you can recover the old contents while preserving the newer version. Each stored version consumes space. A normal delete can leave old versions behind a delete marker.

### Live test · Can the server read the original file?

Use the EC2 shell only once connected. The console tests above use your signed-in identity. The checks below use the credentials available to the server. Avoid entering access keys or running aws configure.

```bash
bucket='YOUR-BUCKET'
aws sts get-caller-identity --query Arn --output text
aws s3 ls "s3://$bucket/"
aws s3 cp "s3://$bucket/test.txt" -
```

Confirm the expected assumed-role ARN before continuing. The last command prints the dummy text to the terminal. Use it only with the harmless lab file.

| Request | Permission | Result to expect from Day 1 alone |
|---|---|---|
| `aws s3 ls` | `s3:ListAllMyBuckets` | Account-wide discovery denied |
| List the named bucket | `s3:ListBucket` | Its keys appear |
| Read the current test.txt | `s3:GetObject` | Known file contents appear |
| Read recovery.txt | `s3:GetObject` on a different key | Denied |

If you see 403, verify the exact key exists using the authorized console identity. Inspect the role's resource ARNs, explicit denies, permissions boundary, applicable organization controls, bucket policy and endpoint policy. A customer-managed KMS key can also require decrypt permissions. Capture the redacted error before making one change at a time.

### Storage comparison

- **EBS:** EC2 → Volumes → select an authorized test disk. Record size, type and Availability Zone. In a sandbox, take a consistent snapshot of a quiet test volume, restore to a new volume in the intended zone and compare a known file on a disposable host. Never format the restored volume to inspect it.
- **EFS:** In the EFS console inspect mount targets, subnet placement and security groups. Sketch two servers sharing a directory over NFS on TCP 2049. Limit the source to the client security group.
- **S3:** Use object keys and version IDs for recovery. An object prefix such as `backups/` behaves differently from a mounted Linux directory.

## Sunday lab · Deploy Nginx and prove recovery

Use a fresh, disposable Ubuntu host for this example. Do not overwrite a live site's configuration. These are Linux commands inside the server.

```bash
sudo apt update
sudo apt install -y nginx
sudo systemctl enable --now nginx
printf '%s\n' '<h1>DevOps practice</h1>' | sudo tee /var/www/html/lab.html
sudo nginx -t
curl -fsS http://localhost/lab.html
sudo ss -ltnp | grep ':80 '
```

For Amazon Linux 2023, replace the two apt lines with `sudo dnf install -y nginx` and use `/usr/share/nginx/html/lab.html` for the default page path. Confirm the configured root if the page returns 404.

1. Verify the local response first. For an external test, restrict lab HTTP port 80 to your current IP and visit `http://PUBLIC-IP/lab.html`. If local access works and external access times out, investigate routing and firewalls before reinstalling Nginx.
2. Day 1 grants no upload access. Use a separate, authorized backup lab role with GetObject and PutObject on `arn:aws:s3:::YOUR-BUCKET/backups/lab.html` only. Keep the original reader role unchanged. Check the active caller and AWS CLI installation on this dedicated backup host.
3. Back up and restore to a temporary directory. Set the page path for your AMI. Stop on errors and compare the restored file before considering any live replacement.

```bash
(
  set -eu
  bucket='YOUR-BUCKET'
  page='/var/www/html/lab.html'
  target=$(mktemp -d)
  aws s3 cp "$page" "s3://$bucket/backups/lab.html"
  aws s3 cp "s3://$bucket/backups/lab.html" "$target/restored.html"
  cmp "$page" "$target/restored.html"
  echo 'PASS - restored bytes match'
)
```

4. Only after a successful manual restore, design a scheduled Bash job. Use absolute paths, log the exit status, prevent overlapping runs with `flock` and alert on a missed backup. Keep version history or use a dedicated dated prefix with scoped permissions. Test the restore again before enabling cron.

## Days 5 to 14 · Console drills

Use existing lab resources or [AWS Builder Labs](https://aws.amazon.com/training/digital/immersive-learning/) for services with hourly costs. If no environment is available, complete the design exercise and record live verification as pending.

| Day | Open in the console | Exercise and evidence |
|---|---|---|
| 5 | EC2 → Load Balancers, Target Groups and Auto Scaling Groups | Trace a listener to the target group. Compare the health check path with /lab.html and read target health reasons. Sketch how a layer 4 NLB differs from an HTTP ALB. Explain minimum, desired and maximum capacity. |
| 6 | Route 53 → Hosted zones, ACM and CloudFront | Follow a sample DNS alias to a distribution, then its origin. Check the certificate names and expiry. For stale content compare the origin response with cache behavior and TTL. Avoid creating a paid hosted zone for inspection. |
| 7 | RDS → Databases, DynamoDB → Tables and ElastiCache | Identify DB endpoints and backup windows. In a sandbox, retrieve one DynamoDB item by key. Draw where a cache would sit. Explain the different responses to failover, slow reads and stale cache entries. |
| 8 | CloudWatch → Metrics and CloudTrail → Event history | Locate EC2 CPUUtilization and choose an alarm threshold and evaluation window. Find a StartInstances or StopInstances event in the correct Region. Record the time and identity type without personal details. |
| 9 | SQS → Queues, Lambda, SNS and EventBridge | Send one dummy message to a sandbox queue, poll for it and observe the visibility timeout before acknowledging it. Draw the event rule, Lambda consumer, dead-letter queue and SNS alert. Explain how to handle duplicate deliveries. |
| 10 | ECR → Repositories, ECS → Clusters and EKS → Clusters | Match a container image digest to a task definition. Inspect a Fargate task's stopped reason and logs. Compare the execution role with the task role. Trace an EKS deployment to its pods without provisioning a new cluster. |
| 11 | KMS → Customer managed keys, Secrets Manager and Systems Manager | Inspect a sandbox key policy and rotation settings without revealing values. Find the managed node status in Systems Manager. Explain why S3 read access alone can fail for an encrypted object. |
| 12 | AWS Backup → Backup vaults and Billing → Cost Explorer | Identify a recovery point, choose an isolated restore target and specify acceptable downtime and data loss. Group costs by service and identify a resource that bills while compute is stopped. |
| 13 | VPC → Resource map | Draw the architecture below across two zones. Label each network hop, allowed source and port. Explain which tiers survive losing one zone and how to validate failover. |
| 14 | CloudWatch, CloudTrail, EC2 and IAM | Pick one incident below. Give yourself 15 minutes to identify the caller, failed operation, evidence, smallest corrective change, verification and rollback. Record what remains unknown. |

### Day 13 design exercise

```mermaid
flowchart TD
  U["Browser"] --> D["Route 53 DNS lookup"]
  U -->|HTTPS| L["Public ALB across two zones"]
  L --> A["Private app in zone A"]
  L --> B["Private app in zone B"]
  A --> R["RDS writer endpoint"]
  B --> R
  R --> P["Primary database"]
  P -->|Replication| S["Standby in another zone"]
  A --> V["S3 gateway endpoint"]
  B --> V
  V --> K["Private backup bucket"]
```

DNS resolves the destination. The browser then contacts the ALB. Allow application traffic from the ALB security group and database traffic from the application security group. In this design, database failover uses the writer endpoint. Clients must reconnect and retry appropriately.

## Interview practice

| # | Interview question | Answer to practice aloud |
|---|---|---|
| 1 | What did STS prove? | The ARN identified the role session signing the request. S3 evaluates each requested operation separately. |
| 2 | Why can the user read while EC2 fails? | The console user and the instance role have different policies and credentials. |
| 3 | Can a known object be readable when bucket discovery fails? | Yes. Object access can be scoped to its ARN independently of account-wide listing. |
| 4 | Why keep the bucket private? | The workload authenticates through its role. Public access would expose data unnecessarily. |
| 5 | What would you check before granting more permissions? | The active caller, exact action, target ARN, conditions and matching denies. |
| 6 | Why might laptop SSH work but the browser fail? | Public browser Instance Connect uses the regional service as its network source. A laptop-only rule can exclude it. |
| 7 | When would you inspect the SSH key? | For a public-key authentication error, verify the username, private key and host authorization. For a timeout, check network reachability first. |
| 8 | Why can an instance disappear from the list? | A different Region, account or filter can hide it. Check these before launching another. |
| 9 | How do you recover an overwritten file? | Retrieve an earlier version, verify it and write the recovered content to the same key as a new current version. |
| 10 | What does a delete marker do? | It hides the current key from ordinary reads while prior versions can remain stored. |
| 11 | What proves a backup works? | Restore it separately, compare the bytes and check application behavior using the recovered data. |
| 12 | Why does a read-only role fail to back up a page? | Upload needs PutObject on the destination key. Grant it only to the backup workload. |
| 13 | Why test localhost first? | It isolates service and page problems from external networking. |
| 14 | Why can the ALB mark a working server unhealthy? | A wrong path, port, status matcher or blocked health check can fail independently of a manual test. |
| 15 | When is EFS useful? | Several Linux clients need a shared filesystem with directory and file semantics. |
| 16 | What follows an EBS size increase? | Verify the device layout and expand the relevant partition, LVM layers and filesystem as needed. |
| 17 | Which service tells you who stopped EC2? | Check the CloudTrail management event and identity in that Region. |
| 18 | Why can a queue deliver a message twice? | A worker may finish but fail to acknowledge before the visibility timeout. Make repeat processing safe. |
| 19 | What is the recovery point objective? | It is the maximum tolerable loss of recent data measured in time. Test backup frequency against it. |
| 20 | How would you describe the original incident honestly? | I confirmed EC2 role credentials. Listing account buckets failed. I prepared a narrower policy and still need to verify the file read after restoring SSH access. |

## End each session

- [ ] Record the symptom, caller type, action, expected result, actual result and next test. Label simulated and live results separately.
- [ ] Remove temporary lab-only network rules when the test ends. Restore the intended configuration without disturbing shared resources.
- [ ] Stop an EBS-backed lab server normally if keeping it. Leave Skip OS shutdown unchecked. Check volumes, snapshots, public addresses, old object versions and other retained resources for charges.
- [ ] Confirm ownership and retention needs before deleting any resources. Recheck billing after usage updates.

**Evidence template**

| Exercise | Expected | Observed | Next action |
|---|---|---|---|
| Read test.txt from EC2 | Known text appears | Pending after connection failure | Confirm role ARN and retry exact key |
| Recover release 1 | Current file matches original | Pending | Check version IDs and downloaded contents |

## AWS documentation

[Versioning](https://docs.aws.amazon.com/AmazonS3/latest/userguide/manage-versioning-examples.html) · [ListBuckets](https://docs.aws.amazon.com/AmazonS3/latest/API/API_ListBuckets.html) · [ListObjectsV2](https://docs.aws.amazon.com/AmazonS3/latest/API/API_ListObjectsV2.html) · [GetObject](https://docs.aws.amazon.com/AmazonS3/latest/API/API_GetObject.html) · [Instance Connect](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-connect-prerequisites.html) · [EC2 role attachment](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/attach-iam-role.html)
