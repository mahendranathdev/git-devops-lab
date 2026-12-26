# Day 3 · EC2 and Linux operations

[Previous day](AWS-VPC.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-04-STORAGE.md) · [Interview practice](#20-interview-questions)

## EC2 in plain English

Elastic Compute Cloud provides virtual servers. Think of building a Linux VM in VMware. You choose an image, CPU and RAM, a network and disks. AWS also gives the server an API identity, places it in a specific Availability Zone and lets automation replace it. The goal today is to separate **instance state**, **operating-system health** and **application health**.

| Decision | Choose it because | Check before launch |
|---|---|---|
| AMI | Supplies the boot image and block device mapping | Publisher, patch date, Region and CPU architecture |
| Instance type | Sets compute, memory and network capabilities | CPU demand, memory working set, network and EBS limits |
| Subnet and ENI | Determine zone and network identity | Free IPs, routes, private address, DNS |
| Security groups | Allow selected traffic at network interfaces | Allow the app port from the load balancer group |
| EBS root and data disks | Provide persistent block devices | Size, encryption, backup and delete-on-termination settings |
| Instance profile | Supplies an IAM role for the application | Test permissions using the workload identity |
| User data | Starts operating-system initialization | Idempotence, dependency access, logs and no embedded secrets |
| Launch template | Versions repeatable settings for replacement | Approved AMI, bootstrap, role, metadata settings and rollback version |

```mermaid
flowchart TD
  T[Launch template] --> A[EC2 in private subnet]
  L[ALB security group] -->|TCP 8000| N[Application ENI]
  N --> A
  A --> B[EBS root volume]
  A --> D[EBS data volume]
  A --> R[Instance profile role]
  R -->|Read permitted reports| S[S3]
  A --> M[Guest monitoring agent]
```

### Select capacity and cost

Start with a general-purpose family for a balanced web service. Burstable T instances suit variable CPU demand. Monitor credits and surplus credit charges where applicable. Consider C for compute-heavy workers, R for memory-heavy services and G or P for compatible GPU workloads. Compare performance per completed request. An ARM image also needs compatible binaries and container images.

Use On-Demand for flexibility, commitments for a measured baseline and Spot for interruption-tolerant capacity. Compare costs over the full workload including storage, network transfer, public IPv4 and monitoring. Stopping an instance can leave billable resources.

### Learn the lifecycle

```mermaid
stateDiagram-v2
    [*] --> Pending
    Pending --> Running
    Running --> Running: reboot
    Running --> Stopping: stop
    Stopping --> Stopped
    Stopped --> Pending: start
    Running --> ShuttingDown: terminate
    Stopped --> ShuttingDown: terminate
    ShuttingDown --> Terminated
    Terminated --> [*]
```

| Operation | Key consequence |
|---|---|
| Reboot | Guest restarts on the same host under normal operation. RAM contents are lost. |
| Stop and start | Supported EBS-backed instance retains the ID and primary private address. Host may change. Auto-assigned public IPv4 generally changes. Instance-store data is lost. |
| Terminate | Irreversible instance deletion. EBS retention follows each volume setting. An Auto Scaling group may create a replacement. |
| Replace | A new instance boots from the intended template. Local edits and identity assumptions may disappear. |

## Floci lifecycle lab

**Prerequisites** • Bash, Docker with a local daemon, AWS CLI v2, curl, free port 14568 and permission to pull the Floci image. This lab creates an isolated emulator, independent of existing Floci on 4566. The Floci mock mode stores instance records. It does not run SSH, cloud-init, systemd or real EC2 workloads. No AWS account is required.

**Automatic run** • From the updated repository root use these commands.

```bash
cat 07-AWS/floci-ec2-lab.sh
bash 07-AWS/floci-ec2-lab.sh
```

**Manual run** • Choose this instead of automatic mode to practise typing commands. First enter a disposable shell by typing `bash`. Paste each complete block in order. Strict error handling can exit this shell. Keep the endpoint fixed to loopback. Never substitute a production instance ID.

### 1. Start an isolated emulator

Docker publishes the AWS emulator only on loopback. The EXIT trap stops only the container created here. The first run may pull an image. Save the image digest for reproducibility.

```bash
#!/usr/bin/env bash
set -euo pipefail
for t in docker aws curl; do
  command -v "$t" >/dev/null || { echo "Missing $t"; exit 1; }
done
docker version >/dev/null
aws --version
cid=$(docker run -d --rm -p 127.0.0.1:14568:4566 \
  -e FLOCI_SERVICES_EC2_MOCK=true floci/floci:latest)
echo "Temporary emulator $cid"
trap 'docker stop "$cid" >/dev/null || echo "Inspect $cid"' EXIT
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
for n in {1..30}; do
  if curl -fs --max-time 2 http://127.0.0.1:14568/_floci/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 3 http://127.0.0.1:14568/_floci/health
echo
```

### 2. Build a private subnet and security group

The ec function pins every request to Floci. field extracts an output value with a JMESPath query. VPC, subnet and group IDs come from this run. No inbound SSH rule is needed.

```bash
unset AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SECURITY_TOKEN AWS_SESSION_TOKEN
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
ec() {
  aws --region us-east-1 --endpoint-url http://127.0.0.1:14568 ec2 "$@"
}
field() {
  local query=$1 result
  shift
  result=$(ec "$@" --query "$query" --output text) || return 1
  [[ -n "$result" && "$result" != None ]] || { echo "Missing $query" >&2; return 1; }
  echo "$result"
}
vpc=$(field Vpc.VpcId create-vpc --cidr-block 10.20.0.0/16)
sub=$(field Subnet.SubnetId create-subnet --vpc-id "$vpc" \
  --availability-zone us-east-1a --cidr-block 10.20.11.0/24)
sg=$(field GroupId create-security-group --group-name ec2-study \
  --description "Day 3 private server" --vpc-id "$vpc")
echo "Network $vpc $sub $sg"
```

### 3. Launch one instance and apply tags

The image ID is a Floci Amazon Linux 2023 example. Real AMI IDs depend on Region and publisher. Instance tags help identify ownership and purpose. Never store secrets there.

```bash
id=$(field 'Instances[0].InstanceId' run-instances \
  --image-id ami-0abcdef1234567891 --instance-type t3.micro \
  --subnet-id "$sub" --security-group-ids "$sg" --count 1)
[[ "$id" == i-* ]] || { echo "Unexpected instance ID"; exit 1; }
ec create-tags --resources "$id" --tags Key=Name,Value=day03-api Key=Environment,Value=lab
echo "Created $id"
```

### 4. Inspect the record and verify readiness of the API state

RunInstances returns Instances directly. DescribeInstances nests them inside Reservations. A running state proves the API transition only. Inspect the subnet and tags.

```bash
expect_state() {
  local state attempt
  for attempt in {1..30}; do
    state=$(field 'Reservations[0].Instances[0].State.Name' describe-instances --instance-ids "$id") || return 1
    if [[ "$state" == "$1" ]]; then echo "PASS $id $state"; return 0; fi
    sleep 1
  done
  echo "Wanted $1, got $state" >&2
  return 1
}
expect_state running
ec describe-instances --instance-ids "$id" --output table \
  --query 'Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,IP:PrivateIpAddress,Subnet:SubnetId,State:State.Name}'
ec describe-tags --filters "Name=resource-id,Values=$id" --output table
```

### 5. Stop and start the same instance

Expect the same instance ID to report stopped and running. In production drain traffic first and confirm storage and Auto Scaling behavior before stopping anything.

```bash
ec stop-instances --instance-ids "$id"
expect_state stopped
ec start-instances --instance-ids "$id"
expect_state running
```

### 6. Terminate the disposable record

Run only inside this child shell. Check the termination response. Type `exit` after this block to remove the temporary container. Automatic mode cleans up on exit.

```bash
ec terminate-instances --instance-ids "$id"
echo "Termination requested for $id. The EXIT trap removes the temporary emulator."
```

**Success criteria** • The same ID appears in three PASS lines in order, running, stopped, running. The termination command must complete. Check cleanup with `docker ps --filter publish=14568`. If launch fails, check the image version, startup health, port collision and mock setting. The script has been checked with simulated responses. The live Floci run remains unverified.

## Investigate an unhealthy EC2 server

Start with impact, exact instance ID, Region, AZ, recent changes and whether other replicas can take load. Preserve logs before restarting. The commands below are inspections. Use authorized systems and redact sensitive output.

```mermaid
flowchart TD
  A[API unavailable] --> B{Instance running?}
  B -->|No| C[Lifecycle and scaling activity]
  B -->|Yes| D{Status checks healthy?}
  D -->|No| E[Host, guest or EBS evidence]
  D -->|Yes| F{Local request works?}
  F -->|No| G[Process, ports and dependencies]
  F -->|Yes| H[Target health and network path]
```

**Step A · Optional real AWS account.** Replace placeholders after verifying your read-only profile. These commands are separate from Floci.

```bash
ops() { aws --profile ops-readonly --region ap-south-1 --no-cli-pager "$@"; }
ops sts get-caller-identity
instance=i-REPLACE
ops ec2 describe-instances --instance-ids "$instance" \
  --query 'Reservations[].Instances[].[State.Name,InstanceType,Placement.AvailabilityZone,SubnetId,PrivateIpAddress]'
ops ec2 describe-instance-status --include-all-instances --instance-ids "$instance"
ops ec2 describe-volumes --filters "Name=attachment.instance-id,Values=$instance" \
  --query 'Volumes[].[VolumeId,State,Size,VolumeType]'
```

**Step B · Run on a Linux lab VM or approved guest.** Use your actual app port and health path.

```bash
uptime
nproc
free -h
vmstat 1 5
df -hT
df -i
lsblk -f
systemctl --failed
ss -lnt
ip route
journalctl -b -p err --no-pager | tail -20
curl --max-time 4 -sS -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:8000/health
```

The first vmstat row summarizes activity since boot. Compare subsequent samples. Check runnable tasks, blocked tasks, swap movement and I/O wait together. A 404 proves you reached an HTTP listener but may indicate the wrong health path. A local success still leaves the load balancer path untested.

**Step C · Match evidence to action.**

| Symptom | Investigate first | Verify recovery |
|---|---|---|
| System status fails | Underlying AWS host or network impairment. Check service events and healthy replicas. Follow approved recovery or replacement procedure. | Infrastructure checks pass and business requests succeed. |
| Instance check fails | Guest boot, memory pressure, filesystem errors, network configuration. Inspect console or recovery logs. | Guest reachable and critical services started. |
| Attached EBS check impaired | On supported instances inspect volume health, stalled I/O and kernel errors. Preserve data before recovery. | Application reads and writes complete normally. |
| User data failed | Check cloud-init status and /var/log/cloud-init-output.log privately. Check package repository access, DNS, IAM and bootstrap exit status. | A fresh launch from the corrected template succeeds. |
| SSH times out | Verify approved source, route, ACLs, SG, OS firewall and sshd listener. A private host may require Session Manager. | Intended access works without exposing port 22 broadly. |
| SSH permission denied | Confirm correct AMI username, key pair, ownership and permissions. Network connectivity already succeeded. | Authorized login succeeds. |
| CPU high or burst performance drops | Compare top processes, CPU credits, traffic and throttling. Avoid blind scaling if a job is looping. | Compare latency, CPU and completed requests. |
| Disk full | Check blocks and inodes, deleted open files and log growth. Follow the Day 4 storage path before extending. | Free space and service writes recover. |
| ALB unhealthy but localhost works | Check for loopback-only binding, target port, health matcher, SG source and readiness delay. | Target healthy and synthetic issue lookup passes. |
| S3 returns 403 | Inspect actual workload identity, action, key, endpoint and encryption policy. | Required read works and unrelated prefix remains denied. |

[Floci EC2 reference](https://floci.io/floci/services/ec2/) · [EC2 lifecycle](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html) · [Status checks](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/monitoring-system-instance-status-check.html)


## 20 interview questions

1. **AMI or instance type?** The image supplies the initial OS and software. The instance type determines compute and networking capacity.

2. **Stop versus terminate?** Stopping a supported EBS-backed instance preserves its EBS data. Termination removes the instance and deletes volumes configured for deletion.

3. **What survives a replacement?** Only externalized or explicitly retained state. Rebuild local configuration from code.

4. **What is user data?** Launch-time bootstrap input. Common Linux cloud-init configurations run scripts at first boot.

5. **Why use an instance profile?** It supplies a workload role so the SDK can obtain temporary credentials.

6. **System check versus instance check?** Start with underlying AWS infrastructure for the former and guest OS or network configuration for the latter.

7. **Why use Session Manager?** It can provide audited administration without opening inbound SSH when the agent, IAM and endpoints work.

8. **Which metric reveals guest RAM usage?** Collect guest memory with an agent. Basic EC2 CPU metrics alone cannot show it.

9. **How do you patch a fleet?** Build an updated image, test a small batch, monitor service health and replace in stages.

10. **Why might SSH fail while the API works?** SSH uses a different listener, credentials, source allow list and possibly a different route.

11. **Does running mean ready?** No. Verify system checks, guest initialization and an application transaction separately.

12. **What is an ENI?** A virtual network interface carrying addresses and associated security groups. Inspect the one receiving the traffic.

13. **Why use IMDSv2?** Its session token requirement adds protection for instance metadata requests. Confirm SDK compatibility before requiring it.

14. **Why does a T instance slow down?** Inspect CPU credits and credit mode alongside utilization. Sustained demand may warrant a different family.

15. **How do you choose ARM or x86?** Check AMI architecture, application binaries and image platforms, then benchmark the actual workload.

16. **What happens to a public IP on stop and start?** An auto-assigned public IPv4 generally changes. Use a stable service endpoint for clients.

17. **Can Spot run a web service?** Yes with interruption handling, redundant capacity, draining and appropriate fallback. Avoid relying on one interruptible server.

18. **Why did a stopped server get replaced?** Auto Scaling may treat it as unhealthy and restore desired capacity. Coordinate maintenance through the group.

19. **How do you keep a data disk after termination?** Review DeleteOnTermination on the actual block mapping and maintain tested independent backups.

20. **How would you investigate a failed boot?** Check status signals, console output, recent kernel or fstab changes and recovery options before modifying the root disk.
