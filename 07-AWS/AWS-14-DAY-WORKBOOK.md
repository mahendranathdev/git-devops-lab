# AWS DevOps | 14-day practical workbook

[All topic notes](AWS-ALL-TOPICS.md) · [More incident practice](DEVOPS-WORKBOOK.md) · [Architecture](AWS-ARCHITECTURE.md)

**280 interview questions with answers across 14 linked lessons.** Open the day links for the complete labs and all 20 answers per day. The short reviews below repeat the first ten for Days 3–14.

Each day, read the lesson, reproduce the exercise, then explain the incident aloud without looking at the answers. Run local examples from the repository root in a disposable practice environment. Replace placeholders with lab values. Use only approved environments and sanitize evidence before publishing. A study day can take more than one session.

| Day | Topic | Interview answers |
|---|---|---|
|1|[IAM and STS](AWS-IAM.md)|20|
|2|[VPC networking](AWS-VPC.md)|20|
|3|[EC2 and Linux operations](AWS-EC2.md)|20|
|4|[EBS, S3 and EFS](DAY-04-STORAGE.md)|20|
|5|[Load balancing and Auto Scaling](DAY-05-LOAD-BALANCING.md)|20|
|6|[Route 53, ACM and RDS](DAY-06-DNS-RDS.md)|20|
|7|[Terraform foundations](DAY-07-TERRAFORM.md)|20|
|8|[Terraform state and safe changes](DAY-08-TERRAFORM-STATE.md)|20|
|9|[Jenkins and continuous integration](DAY-09-JENKINS.md)|20|
|10|[CI/CD, ECR and ECS](DAY-10-ECS.md)|20|
|11|[Kubernetes and EKS](DAY-11-KUBERNETES.md)|20|
|12|[Monitoring, logging and SRE](DAY-12-MONITORING.md)|20|
|13|[Security and disaster recovery](DAY-13-SECURITY-DR.md)|20|
|14|[System design and mock interview](DAY-14-SYSTEM-DESIGN.md)|20|

## Day 1 · IAM

[Full lesson and 20 answers](AWS-IAM.md) · [Script](floci-iam-lab.sh)

Separate who can assume a role from what that role can access. Run `bash 07-AWS/floci-iam-lab.sh` after checking prerequisites. Explain the allowed report read, the implicit denial for the private prefix and the explicit upload denial.

## Day 2 · VPC

[Full lesson and 20 answers](AWS-VPC.md) · [Script](floci-vpc-lab.sh)

Draw six subnets and four custom route tables. Run `bash 07-AWS/floci-vpc-lab.sh` after reading the lesson. Explain why losing the default route in app B affects external destinations but leaves the local route in place. The emulator verifies configuration only.

## Day 3 · EC2 and Linux operations

Treat an instance as a replaceable server. An AMI supplies the starting disk image. A launch template records the image, instance type, networking and instance profile. Bootstrap scripts should tolerate retries. Keep durable data outside the replaceable host.

- [ ] **Practical task** • On a Linux lab VM run `uptime`, `systemctl --failed`, `ss -lnt` and `journalctl -b -p err --no-pager | tail -20`. Record one active listener and its service. On a local VM these checks practise OS diagnosis only.



**Incident practice** • A replacement VM passes status checks but never enters service. Compare cloud-init output, service status, listener, local HTTP response and target health against a working VM. Restore the previous launch template version if the new image is defective.

### Interview practice for day 3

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

## Day 4 · EBS, S3 and EFS

Use EBS for block storage, S3 for objects and EFS for shared NFS files. For LVM inspect device, partition, physical volume, volume group, logical volume and filesystem in that order. The layer holding unused capacity determines the next operation.

- [ ] **Practical task** • Run `lsblk -f`, `findmnt -T /var`, `df -hT /var`, `df -i /var` and, on LVM hosts, `sudo pvs`, `sudo vgs`, `sudo lvs`. On your Floci host inspect and run [the S3 lab](floci-s3-lab.sh) with `bash 07-AWS/floci-s3-lab.sh`. Expect matching bytes after download.



**Incident practice** • An expanded EBS disk appears in lsblk but df is unchanged. Identify which layer still reports the old size. Back up and verify the device before any resize. An existing filesystem expansion normally needs no new fstab entry.

### Interview practice for day 4

1. **Why can /var grow with /?** When findmnt shows the same filesystem, the two paths share its free capacity.

2. **Can VFree be zero while df shows free space?** Yes. LVM capacity may be assigned to an LV while files use only part of its filesystem.

3. **XFS versus ext4 growth?** After the underlying device grows, XFS uses xfs_growfs on a mounted path. ext4 uses resize2fs on the device.

4. **Can EBS attach directly across AZs?** The volume and target instance must be in the same AZ. Restore a snapshot into another AZ if needed.

5. **Why use EFS?** Multiple clients can share a file hierarchy through NFS. Check mount targets, port 2049 and file permissions.

6. **Is S3 a normal Linux disk?** It exposes bucket and object APIs. POSIX filesystem behavior cannot be assumed.

7. **How can deleted objects be recovered?** With prior versioning, inspect versions and delete markers. Backups and retention controls may also help.

8. **Why use lifecycle policies?** Transition or expire objects according to retention and retrieval needs.

9. **How do you check a copy?** Compare content or a suitable checksum. Multipart S3 ETags are not always file MD5 hashes.

10. **Why can df show full but du not explain it?** Check deleted open files, hidden mount contents, reserved blocks and filesystem scope.

## Day 5 · Load balancing and Auto Scaling

A listener receives connections. Rules select a target group. Health checks determine target eligibility. An Auto Scaling group maintains capacity using a launch template and scaling policies. Plan enough spare capacity during updates.

- [ ] **Practical task** • Draw two AZs with two targets each. At 100 requests per second per target, calculate one-AZ capacity. Replay `python3 07-AWS/cloud-drill.py` to see why checking only / can miss a broken issue API. This simulates application behavior locally.



**Incident practice** • A deployment creates 502 responses. Identify whether the ALB or target generated them using logs. Check protocol mismatch, connection resets, malformed responses and the new revision. Drain or revert the faulty revision and verify a business request.

### Interview practice for day 5

1. **ALB versus NLB?** ALB understands HTTP hosts and paths. NLB handles transport connections such as TCP and UDP.

2. **Does a healthy target prove the entire app works?** Only the configured health check passed. Add a synthetic transaction.

3. **How much capacity remains in the exercise?** Two targets remain, or 200 requests per second before safety margin.

4. **What is desired capacity?** The current target instance count bounded by minimum and maximum settings.

5. **Why use warmup?** New capacity needs time to initialize before its metrics represent steady operation.

6. **Why drain a target?** Give in-flight work time to finish before stopping the process.

7. **What does an ALB 504 suggest?** Check connection and response timeouts, target saturation and slow downstream work.

8. **What if all registered targets are unhealthy?** An ALB can fail open. Do not assume all traffic will stop.

9. **Why scale on request count?** When work per request is stable it may track demand better than CPU.

10. **How do you avoid sticky-session problems?** Store shared session state outside instances or use a suitable token design.

## Day 6 · Route 53, ACM and RDS

DNS resolves the service name. TLS verifies the hostname and protects the connection. The application connects to its database endpoint separately. Use private database subnets and restrict access to application identities and network paths.

- [ ] **Practical task** • Try `dig +short example.com A` and `curl -IsS --max-time 10 https://example.com/`. Draw an alias to an ALB and a PostgreSQL endpoint behind the app. Calculate the effect of scaling 4 replicas to 12 at 20 database connections each.



**Incident practice** • After failover, the application keeps using an old database IP. Check resolver caching, pool lifetime, endpoint use and reconnection behavior. Restore a healthy pool and confirm a synthetic read and write in a sandbox.

### Interview practice for day 6

1. **Alias versus CNAME?** Route 53 aliases can target supported AWS resources at a zone apex. A CNAME cannot occupy the apex.

2. **What does TTL control?** How long a recursive resolver can normally cache an answer.

3. **Why can DNS work while HTTPS fails?** Check hostname coverage, certificate chain, expiry and listener configuration.

4. **Where should an ALB certificate be?** In the Region of the ALB. CloudFront viewer certificates in ACM use us-east-1.

5. **Why keep ACM DNS validation records?** They support continued domain validation for eligible managed renewal.

6. **How many connections in this exercise?** Potential demand rises from 80 to 240. Compare against the DB limit and reserve administrative capacity.

7. **Multi-AZ or read replica?** Traditional Multi-AZ DB instance standby supports failover. A read replica serves reads. Multi-AZ DB clusters also have readable instances.

8. **Why might reads appear stale?** Replica lag or application caching. Read from the writer when consistency requires it.

9. **What does point-in-time restore produce?** A separate restored database resource. Validate it before changing the application endpoint.

10. **Why is database TCP success insufficient?** Credentials, TLS policy, database privileges and query health are separate checks.

## Day 7 · Terraform foundations

Terraform compares declared resources, recorded state and provider observations to produce a plan. The repository exercise uses only variables and a CIDR function. It does not deploy AWS resources.

- [ ] **Practical task** • Read [main.tf](network/main.tf). Run `terraform -chdir=07-AWS/network init -backend=false`, then `terraform -chdir=07-AWS/network validate` and `terraform -chdir=07-AWS/network plan`. Match the six calculated addresses to Day 2.

```bash
# Expect input validation to reject the duplicate 1
terraform -chdir=07-AWS/network plan -var='subnet_numbers={public_a=1,public_b=1,app_a=11,app_b=12,db_a=21,db_b=22}'
```

**Incident practice** • A proposed subnet overlaps another. Reproduce with the invalid plan below. Expect a validation failure before any resources are created. Restore unique numbers and repeat.

### Interview practice for day 7

1. **What is HCL?** Terraform's configuration language for describing values and infrastructure.

2. **What does init do?** Prepares the working directory, dependencies and configured backend unless disabled.

3. **Does validate test AWS access?** No. It checks configuration consistency and syntax.

4. **Does plan normally deploy infrastructure?** No. It proposes operations. Providers may still read live resources.

5. **What does cidrsubnet do here?** It adds eight prefix bits to /16 and chooses a /24 by index.

6. **Why validate inputs?** Catch duplicates or out-of-range values before deployment.

7. **What is a variable?** An input that lets callers supply configuration values.

8. **What is an output?** A named result exposed by a configuration.

9. **Why use a module?** Package a repeatable design with defined inputs and outputs.

10. **Does the sample create a subnet?** No. It computes address strings. A provider resource would be needed to create real subnets.

## Day 8 · Terraform state and safe changes

State maps Terraform addresses to provider objects. Restrict access, protect state versions and coordinate writers with backend locking where supported. A state file or saved plan can contain sensitive values.

- [ ] **Practical task** • In a disposable copy of the network exercise change subnet index 12 to 13 and run plan. Identify the changed CIDR. Explain which live application routes, allow lists and workloads would need review if a real subnet changed.



**Incident practice** • A pipeline wants to replace a production database. Stop before applying. Check environment, account, state backend, resource rename, immutable attribute changes and backups. Use reviewed migration steps and compare the next plan.

### Interview practice for day 8

1. **What is drift?** A difference between actual infrastructure and intended configuration.

2. **Why use remote state?** Teams need a shared, access-controlled source of resource mappings.

3. **Why lock state?** Prevent concurrent writers from corrupting shared state.

4. **When is force-unlock appropriate?** Only after proving the owning operation is gone and verifying the lock identity.

5. **Does sensitive remove data from state?** No. It mainly controls presentation. Protect the stored data.

6. **What does import do?** Associates an existing object with a Terraform address. Reconcile configuration before applying changes.

7. **How do you rename safely?** Use an appropriate moved block and check the plan for unintended replacement.

8. **What is a saved plan?** A reviewable set of proposed operations that should be protected like sensitive state.

9. **Why pin provider versions?** Reduce unexpected changes and separately review upgrades.

10. **How do you roll back?** Review a corrective configuration and fresh plan. Restoring state alone does not restore destroyed data.

## Day 9 · Jenkins and continuous integration

A Jenkinsfile defines the pipeline in Git. Agents execute stages. Separate compilation and tests from privileged publishing and deployment. For a Python API, test the code and build an image from the reviewed commit.

- [ ] **Practical task** • In a disposable checkout with Jenkins configured, place the sample pipeline below in a practice branch. Use a Linux agent with Python 3. Make a test fail locally and confirm the job stops. This example tests the simulator only.

```groovy
pipeline {
    agent { label 'linux' }
    stages {
        stage('Check syntax') {
            steps { sh 'python3 -m py_compile 07-AWS/cloud-drill.py' }
        }
        stage('Check recovery') {
            steps { sh 'python3 07-AWS/cloud-drill.py' }
        }
    }
}
```

**Incident practice** • A build passes locally but fails on an agent. Compare working directory, tool versions, dependency lock files, environment and agent permissions. Reproduce from a clean checkout before clearing caches.

### Interview practice for day 9

1. **Controller versus agent?** The controller coordinates work. Agents run build steps.

2. **Why store Jenkinsfile in Git?** Review pipeline changes alongside application changes.

3. **What is a stage?** A named phase such as build, test or publish.

4. **How does a shell failure affect a build?** A nonzero exit normally fails the Jenkins sh step unless handled.

5. **Why use isolated agents?** Reduce stale workspace effects and exposure between builds.

6. **How do you protect secrets?** Use scoped credentials, short-lived roles and trusted jobs. Avoid printing secrets.

7. **Why avoid deploying from arbitrary pull requests?** Untrusted changes can run code with the job's permissions.

8. **Cache or artifact?** A cache accelerates future work. An artifact is a build output used later.

9. **How do you trace a build?** Record source commit, build ID, test results and artifact digest.

10. **How do you reduce flaky tests?** Isolate inputs and timing, preserve logs and fix nondeterministic dependencies.

## Day 10 · CI/CD, ECR and ECS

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

### Interview practice for day 10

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

## Day 11 · Kubernetes and EKS

A Deployment manages desired replicas using ReplicaSets. Pods run containers. A Service selects matching Pods, and EndpointSlices represent destinations. EKS manages the Kubernetes control plane. Teams still own workload configuration, access and appropriate compute choices.

- [ ] **Practical task** • Use the local Kubernetes commands below after checking context. Compare one Pod's labels, its readiness and the matching Service selector. Draw the path from load balancer to Service to ready Pod.

```bash
kubectl config current-context
# Continue only on a local practice cluster
kubectl get deploy,pods,svc,endpointslices -n default
kubectl get pods -n default --show-labels
kubectl get events -n default --sort-by=.metadata.creationTimestamp
```

**Incident practice** • A Pod is Running but receives no requests. Check readiness, selector labels, EndpointSlices, targetPort and the actual listener. Review network policy and ingress controller status after confirming endpoints.

### Interview practice for day 11

1. **Pod versus container?** A Pod groups containers sharing a network namespace and potentially volumes.

2. **Why use a Deployment?** Maintain replicas and manage controlled rollouts.

3. **Readiness versus liveness?** Readiness governs traffic eligibility. Liveness can trigger a restart.

4. **Why use a startup probe?** Allow slow initialization before liveness and readiness checks take over.

5. **Requests versus limits?** Requests inform scheduling. CPU limits can throttle and memory limit breaches can cause OOM termination.

6. **What does Pending suggest?** Check scheduling events, resource requests, taints, storage and IP availability.

7. **ImagePullBackOff?** Inspect registry path, credentials and network reachability.

8. **CrashLoopBackOff?** Read previous logs and termination reason before changing probes.

9. **How should a Pod access S3?** Assign a scoped workload identity such as EKS Pod Identity or IRSA.

10. **Why monitor subnet headroom?** Common EKS VPC CNI setups consume VPC addresses for Pods and can exhaust subnet capacity.

## Day 12 · Monitoring, logging and SRE

Use CloudWatch for AWS metrics and logs, CloudTrail for recorded API activity, Prometheus for time-series metrics and Grafana for visualization. Use traces for latency across dependencies. Correlate with revision and timestamp.

- [ ] **Practical task** • Run `python3 07-AWS/cloud-drill.py`. Compare the root endpoint and issue lookup during v2. Write one synthetic check for issue content and one alert for elevated error ratio with a minimum request count.



**Incident practice** • CPU is low but users report slowness. Compare p95 latency by route and dependency. Check database connection waits, DNS, downstream calls and queue age. Verify the same customer operation after mitigation.

### Interview practice for day 12

1. **What are the four golden signals?** Latency, traffic, errors and saturation.

2. **Why use p95?** It reveals slow requests hidden by averages. Five percent can be slower still.

3. **SLI versus SLO?** An SLI is a measured indicator. An SLO is the target over a window.

4. **How many failures at 99.9% across 100,000 requests?** 100 failures consume the full error budget.

5. **CloudTrail versus CloudWatch?** CloudTrail helps identify recorded API activity. CloudWatch observes workload and service signals.

6. **Why is an S3 read absent from event history?** Object-level access requires data-event logging. Management-event history is insufficient.

7. **Why avoid request IDs as metric labels?** Unbounded unique values create excessive series. Put IDs in logs and traces.

8. **How does a synthetic check help?** It validates user-visible behavior even when host monitoring is green.

9. **What deserves a page?** An actionable urgent impact or a credible rapid threat to the service objective.

10. **What belongs in a postmortem?** Impact, timeline, contributing factors, recovery, prevention owners and dates.

## Day 13 · Security and disaster recovery

Separate human, deployment and runtime permissions. Protect keys and logs, manage secrets outside images and review access regularly. A recovery plan must include keys, network paths, dependencies and owners as well as the data.

- [ ] **Practical task** • Classify the application secrets, identify callers that need each one and sketch a rotation sequence. Run the local file restore below. Then design a database restore into an isolated network and decide how to validate actual queries.

```bash
(
  set -eu
  d=$(mktemp -d)
  trap 'rm -f "$d/original" "$d/copy" "$d/restored"; rmdir "$d"' EXIT
  printf 'issue 101\n' > "$d/original"
  cp "$d/original" "$d/copy"
  cp "$d/copy" "$d/restored"
  cmp "$d/original" "$d/restored"
  echo 'PASS: file content restored'
)
```

**Incident practice** • An accidental deletion replicated to the standby. Preserve evidence, isolate affected writes, identify the last valid recovery point and restore separately. Validate record counts and application behavior before controlled cutover.

### Interview practice for day 13

1. **How should humans access AWS?** Prefer federation, temporary sessions and MFA.

2. **How do you respond to a leaked key?** Contain it immediately, investigate activity and sessions, restore access safely and clean up exposed copies.

3. **Why can a secret read fail after rotation?** The application may cache credentials or lack permission on the new key or secret version.

4. **Why use KMS?** Control encryption key usage and authorization. Check key policy as well as identity access.

5. **What does WAF inspect?** Supported web requests. It does not replace network or identity controls.

6. **RPO versus RTO?** RPO limits tolerable data loss in time. RTO limits recovery duration.

7. **Failure 10:00, restore 10:35, last record 09:42?** 35 minutes to restore and 18 minutes of data loss.

8. **Does that meet 60-minute RTO and 15-minute RPO?** Recovery time meets target. Data loss exceeds target by three minutes.

9. **Why test restores?** A backup can be unreadable, incomplete, too slow or missing required keys.

10. **Why isolate backup access?** Reduce the chance that the same compromised identity can damage both production and recovery copies.

## Day 14 · System design and mock interview

Start with users, traffic, peak load, latency, availability, data retention, cost and recovery requirements. Choose the simplest architecture meeting them. Describe request flow, release flow and failure recovery separately.

- [ ] **Practical task** • Use the [eight design examples](AWS-SYSTEM-DESIGN.md). Draw an issue API for 200 requests per second, with each task tested at 75 requests per second. Require survival of one AZ failure across two zones. Include a database, report storage and monitoring.



**Incident practice** • A zone fails during a rollout. Pause the rollout, measure remaining healthy capacity and dependency health, then restore service while preserving rollback options. Check synthetic requests and update the incident timeline.

### Interview practice for day 14

1. **What is the bare minimum task count in the exercise?** Three per AZ, six total, leaves 225 requests per second after losing one AZ. Add operational headroom.

2. **How do you protect the DB?** Private subnets, limited app access, encryption, monitored connections and tested recovery.

3. **Where do uploaded files go?** S3 for durable objects. Store metadata and ownership in the database.

4. **How do you process long-running exports?** Queue work, return a job ID and let idempotent workers store results.

5. **Why use a dead-letter queue?** Isolate repeatedly failing work for inspection before controlled retries.

6. **What belongs in a cache?** Frequently read data with a clear expiry and invalidation policy. Avoid leaking private responses.

7. **How would you cut costs?** Measure by service and workload, rightsize, review retention and transfer charges, then validate reliability.

8. **How do you connect an office?** Plan nonoverlapping networks, redundant VPN or Direct Connect, routing and private DNS.

9. **What changes for an AI feature?** Separate inference capacity, enforce request limits and monitor queue delay, GPU memory, latency and cost.

10. **How do you demonstrate readiness?** Show a reproducible lab, diagram, rollback evidence and recovery test. Label simulated results accurately.

## Portfolio evidence

Save one page per lab with the goal, diagram, command, expected result, observed result, failed check, fix, verification and cleanup. Note whether you used a simulation, a local emulator or actual infrastructure. For each interview answer, give one example and one limitation.
