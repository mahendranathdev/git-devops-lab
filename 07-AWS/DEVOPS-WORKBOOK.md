# Cloud DevOps field workbook

## 01   What to learn on any cloud
Start with AWS and your FastAPI issue tracker. For each skill, produce evidence that another engineer can reproduce. Repeat the design on another provider only after you can explain what failed and why it recovered.

### Translate the job, then the product name
```text
Task               AWS               Azure                 Google Cloud
Run a Linux VM     EC2               Virtual Machines      Compute Engine
Isolate traffic    VPC               Virtual Network       VPC
Grant app access   IAM role          Managed identity      Service account
Store objects      S3                Blob Storage          Cloud Storage
Run Kubernetes     EKS               AKS                   GKE
Observe service    CloudWatch        Azure Monitor         Cloud Monitoring
Store images       ECR               Container Registry    Artifact Registry
```
These are starting points. Identity rules, network scope and defaults differ. For example, AWS VPCs are regional while Google Cloud VPC networks are global with regional subnets. Redraw your routes before translating a design.

### Make a portfolio that you can defend
For each exercise record the environment, expected result, observed result, evidence, action, verification and cleanup. State whether you used a local simulation, Floci or real infrastructure. Never present simulated downtime as a customer incident.

### Suggested order for a working week
Day 1. Run the local incident drill twice. Day 2. Verify Floci storage and distinguish identity from access. Day 3. Plan the network in Terraform. Day 4. Deploy and inspect the Docker app. Day 5. Design a CI gate and rollback. Day 6. Investigate Kubernetes and monitoring scenarios. Day 7. Explain the design and answer five questions aloud.

### Prerequisites
Work from the repository root on a dedicated Linux lab host. The first drill needs only Python 3.8 or later. Later exercises specify optional tools. No live cloud resources are created by the supplied Python or Terraform files.


## 02   Incident drill  /  catch a false green

### Run a real HTTP test against a simulated release
```bash
python3 07-AWS/cloud-drill.py
```
The script starts a temporary HTTP server bound to loopback on an available port. It uses synthetic issue 101. The server models a broken dependency in release v2. Your original FastAPI service stays untouched.
```mermaid
flowchart TD
 A[Candidate v2] --> B[Root returns 200] --> D[Reject and restore v1]
 A --> C[Issue route returns 503] --> D
```

### Predict the evidence
The baseline returns 200 on both routes. In v2 the process still responds at / but the issue request returns 503. The final run switches back to v1 and checks the status and exact JSON data. A PASS means the exercise detected and recovered from the injected fault.

### Explain the decision
A probe that checks only / would approve a broken release. A meaningful smoke test reads a known synthetic record and checks the content. For production keep liveness lightweight, use readiness to decide whether to route requests and run a separate end-to-end test. Avoid restarting every replica for a shared database outage.

### Try a second fault
```bash
(
  scratch=$(mktemp -d) || exit 1
  trap 'rm -f "$scratch/test.py"; rmdir "$scratch"' EXIT
  sed 's/503, {"error": "dependency unavailable"}/200, []/' \
    07-AWS/cloud-drill.py > "$scratch/test.py"
  python3 "$scratch/test.py"
)
```
The broken release now returns HTTP 200 with an empty array. The data check must still detect the regression. Explain why a status-only alert would miss the impact. The script deliberately exits successfully after recovery. A real release gate must separately mark the candidate as failed even if rollback succeeds.


## 03   Cloud storage and least privilege

### Rehearse a restore with Floci
Use the Floci host and requirements in AWS-FOUNDATIONS.md section 6. Inspect the local endpoint and dummy credentials before running. The Bash script creates a unique local bucket, writes a synthetic record, downloads a separate copy and checks its bytes.
```bash
bash -n 07-AWS/floci-s3-lab.sh
bash 07-AWS/floci-s3-lab.sh
```
Record the key and whether the cleanup message appeared. A passing syntax check cannot prove service availability. The emulator may differ in policy enforcement. Do not remove the endpoint option if the local call fails.

### Investigate three symptoms
Connection refused. Check the listening port and container status. Confirm the CLI is on the emulator host. A container's own loopback points to itself.
Access denied. Identify caller, resource, action and endpoint. Distinguish object permissions from bucket listing. In AWS also review endpoint policies, SCPs and KMS access. Grant only the missing operation if approved.
Byte mismatch. Preserve the remote lab object. Verify bucket name, key and source version. The script removes its local temporary files. Repeat with fresh synthetic data after the cause is understood.

### Design a real recovery check
An S3 round trip proves the test bytes survived. For production, schedule backups with retention, restore into an isolated destination and check application-level reads. Document the backup timestamp and restore duration. Compare those with the business recovery targets.

### Evidence challenge
The last good backup is 09:40, the outage starts at 10:00 and service returns at 10:18. If the targets are 15 minutes of data loss and 30 minutes to recover, the 18-minute restore meets the time target. The 20-minute potential data gap misses the data target by five minutes.


## 04   Terraform  /  reject overlapping subnets
Use Terraform 1.3 or later. The included module only calculates outputs. It contains no provider, backend declaration or cloud resources. Copy it into a temporary directory to avoid changing existing Terraform state.
```bash
(
  set -eu
  lab=$(mktemp -d)
  cp 07-AWS/network/main.tf "$lab/"
  cd "$lab"
  terraform init -backend=false
  terraform validate
  terraform plan -input=false
  echo "The next plan should fail validation"
  terraform plan -input=false \
    -var='subnet_numbers={a=1,b=1,c=11,d=12,e=21,f=22}'
)
```

### Read the output
The first plan should include public_a at 10.20.1.0/24 and app_a at 10.20.11.0/24. Adding eight subnet bits to a /16 creates /24 blocks. The second plan should exit nonzero with the six-distinct-integers message. The temporary folder contains only study files. Remove it after inspection.

### Fix and prove
Repeat the block with b=2. Confirm the second plan also succeeds and inspect all six addresses. The validation checks numbers, not labels, business roles or overlap with office networks. Compare the result with the architecture guide and real address inventory before proposing routes.

### Production review
Review the target account, workspace and backend before planning infrastructure. Investigate replacements, unexpected public access, region changes and deletion of persistent resources. Protect plan and state files as sensitive. Use locking, access controls and versioned recovery. Never force-unlock until the owning operation is confirmed inactive.

### Terraform vs Ansible
Use Terraform to describe infrastructure such as subnets, instances and roles. Use Ansible for repeatable host configuration such as packages and service settings. Agree which system owns each value to avoid competing changes.


## 05   Deliver the repository's FastAPI service

### Docker Engine and Compose v2 on a disposable local VM
Check that the context is local, port 18085 is unused and the project and volume names are fresh. Stop on conflicts. Use a single Bash terminal.
```bash
docker context show
ss -ltn 'sport = :18085'
docker volume ls --filter name=cloudstudy
export LAB_PORT=18085 LAB_TAG=cloudstudy
cloud_compose() {
  docker compose -p cloudstudy -f compose.lab.yaml "$@"
}
cloud_compose ps -a
cloud_compose config -q
cloud_compose up -d --build --wait --wait-timeout 90
cloud_compose port api 8000
curl -fsS --max-time 5 http://127.0.0.1:18085/api/v1/issues
```
Expect a healthy service, loopback mapping and a JSON response. Follow the create and retrieve exercise in DOCKER-DAY-01.md separately to prove persistent writes.

### Find the fault without changing the service
```bash
curl -i --max-time 5 http://127.0.0.1:18085/api/v1/issue
cloud_compose logs --tail 30 api
cloud_compose ps
```
The singular path should return 404. The listener, network and HTTP server worked. Compare the path with the plural route above, retry and verify the result. Restarting a healthy container will not fix a client URL.

### Close the lab
```bash
cloud_compose down
docker volume ls --filter name=cloudstudy
```
This retains the project volume. In a real pipeline use unique project names per run, synthetic test storage and scoped teardown. Never share a production database with CI.


## 06   CI/CD  /  release and rollback review

### Map the pipeline into Jenkins or GitHub Actions
```mermaid
flowchart TD
 A[Reviewed commit] --> B[Application tests] --> D[Build and promote one digest]
 A --> C[Security checks] --> D
```
1. Check out the reviewed commit. Run application tests and scan dependencies. Fail early on a broken test. Record the commit and test summary.
2. Build Dockerfile.lab once. Store the artifact in a private registry. Record its immutable digest, scan findings and build provenance. Promote the same artifact through environments.
3. Deploy to an isolated environment with short-lived credentials. Validate the intended identity, service health and a known data read. Set a timeout. Prevent parallel deployments from overwriting one another.
4. Release gradually. Compare candidate and baseline error ratios, p95 latency and successful writes. Pause or roll back when agreed thresholds are breached. A destructive schema migration can make an older application incompatible.

### Decision exercise
An old version has 4 failed requests out of 2,000. The candidate has 12 failures out of 200. The exercise threshold is 2 percent errors after 100 requests. Calculate 0.2 percent and 6 percent. Stop promotion. Preserve evidence, inspect logs and restore the known-good compatible digest. Recheck data and error rates.

### GitOps variation
Store the desired image digest in reviewed Git configuration. A controller such as Argo CD reconciles the cluster. For a bad change, revert the desired state through the approved path and observe reconciliation. A direct emergency patch can be undone by the controller.

### AI-assisted review
Give an assistant only sanitized error samples and ask for competing hypotheses and read-only checks. Verify proposed commands, target environment and rollback manually. Keep customer logs, secrets and private infrastructure identifiers out of prompts.


## 07   Kubernetes and production monitoring

### Scenario with an optional read-only investigation
A deployment reports running pods, yet the Service cannot serve traffic. Only run these commands against an authorized lab cluster with a devops-lab namespace. Confirm the context first. Substitute the actual workload names. Never publish raw logs.
```bash
kubectl config current-context
kubectl -n devops-lab get deploy,pods,svc -o wide
kubectl -n devops-lab get endpointslices
kubectl -n devops-lab get events --sort-by=.metadata.creationTimestamp
kubectl -n devops-lab describe deployment api
kubectl -n devops-lab logs deployment/api --tail=40
```

### Work the case offline
The Service selects app=api. The new pods carry app=tracker. The EndpointSlice has no ready addresses. Compare selectors with pod labels before changing network rules. Align the intended labels in Git, review the rollout and verify endpoint membership and a synthetic request.
If endpoints exist, check targetPort against the actual listener, readiness results, DNS and NetworkPolicy. For repeated restarts, get the exact pod and container, then inspect previous logs and termination reason before replacing anything.

### Define a service objective
An availability indicator might be successful eligible requests divided by total eligible requests. Define exclusions in advance. At 99.9 percent over 100,000 requests, the budget is 100 failures. With 75 already spent, only 25 remain. Compare the current rate of consumption to the remaining time.

### Interview evidence
Write a six-line incident note covering impact, first observation, likely cause, safest test, corrective action and proof of recovery. Include what would disprove your theory. A useful alert identifies a user-visible symptom and points to the first diagnostic step.


## 08   Hiring signals and updates  /  25 Dec 2026

### How to use the evidence
The examples below draw on a small public sample of role descriptions and two community interview banks. The questions in this workbook are original practice scenarios. They are not a frequency ranking, employer transcripts or a claim that vacancies remain open. Source links are at the end.

### Which jobs should you prepare for?
AWS Cloud Support and Cloud Operations. Start with Linux, DNS, route tables, IAM and monitoring. Demonstrate an incident from symptom to verified recovery. Your existing Linux experience is directly relevant.
Junior DevOps Engineer. Add Git, repeatable Docker builds, Jenkins or GitHub Actions, Terraform plans and a safe rollback. Bosch's description combines AWS, automation and troubleshooting. Nitor's senior role shows a longer-term target for infrastructure automation.
Site Reliability Engineer (SRE). Practise service objectives, paging decisions, error budgets and post-incident actions. Platform Engineer. Build a reusable deployment path with clear defaults, documentation, observability and ownership. Treat these as skill profiles. Titles vary by employer.

### Dated updates worth explaining
16 December 2026. Kubernetes lists 1.38.0 as released. Interview angle: how would you assess deprecated APIs, add-on compatibility and rollout risk? Check managed service support separately before proposing a version.
14 December 2026. AWS announced EKS lifecycle events in EventBridge. Design a rule that routes relevant cluster changes to an operations queue. Correlate the event with user impact, deduplicate and confirm actual cluster state before remediation.

### Longer-term practice
DORA's 2025 AI research highlights the role of underlying engineering practices. Treat generated changes as reviewable suggestions. Add tests, smaller changes and fast feedback. For GitOps, explain desired state, drift and recovery rather than just naming a tool.

### Interview method
Give yourself 60 seconds per answer. Name the symptom, first check, decision and proof. Score 0 for guessing, 1 for identifying a plausible cause, 2 for a safe diagnostic and 3 for also proving recovery. Revisit all answers under 2.


## 09   AWS identity and security

### Practice set 1   /   Questions 1 to 5

### 1. A CI job needs AWS access for ten minutes. How?
Use OIDC federation with a narrowly scoped role. Restrict trust to the intended repository and branch or environment. Check the caller and expiry in the job.

### 2. A key appears in Git history. First action?
Contain exposure by revoking or rotating it through the incident process. Review activity and replace dependent credentials. Removing the line alone leaves the key usable.

### 3. An EC2 program uses the wrong account. Why?
Check the caller from the process environment. Look for an overriding profile or environment credentials before changing the instance role. Avoid printing secret values.

### 4. Can a permissions boundary add missing rights?
No. It restricts identity-based permissions. Examine applicable grants and denies, including resource policy details and organization controls.

### 5. A cross-account role fails. What do you inspect?
Check that the caller can assume the role and the target trust policy accepts it. Review conditions such as external ID, session tags and organization ID.


## 10   AWS identity and security

### Practice set 2   /   Questions 6 to 10

### 6. A bucket must stay private while customers download files. How?
Authorize the requester in the application and issue a short-lived presigned URL for one key. Treat the URL as a bearer credential and avoid logging it.

### 7. A secret rotates but requests fail. Why?
Check the secret version, application cache and existing connection pool. Refresh securely, test a fresh connection and retire old credentials after validation.

### 8. How would you investigate unexpected root activity?
Preserve audit events, notify the security owner and verify the action against approved changes. Follow account recovery procedures and review MFA and access keys.

### 9. How do you isolate test and production?
Use separate accounts and scoped roles, independent state and deployment approvals. Verify the account ID inside the pipeline before writes.

### 10. A developer asks for full admin to fix a 403. What next?
Capture the denied operation and resource, reproduce with an approved identity and propose the smallest change. Add a negative test for adjacent resources.


## 11   Cloud networking and DNS

### Practice set 3   /   Questions 11 to 15

### 11. DNS resolves but HTTPS times out. First checks?
Check the returned address and route, then test TCP 443 from the affected network. Review listener, security groups, ACLs and flow logs before changing DNS.

### 12. The certificate is valid yet curl fails. Why?
Verify hostname, SNI, certificate chain and client time. Inspect the certificate presented from the affected path. Keep verification enabled.

### 13. Why can a private hosted zone fail from the office?
Check VPC association, conditional forwarding and the inbound Resolver endpoint path. Compare queries from office and VPC clients.

### 14. One AZ alone produces errors. What do you compare?
Group failures by target zone. Compare route tables, NAT paths, subnet ACLs and available capacity with the healthy zone.

### 15. How do you investigate a sudden NAT bill?
Group flow records by source and destination. Look for heavy downloads, retries or cross-zone routing. Compare endpoint costs before changing paths.


## 12   Cloud networking and DNS

### Practice set 4   /   Questions 16 to 20

### 16. Why might an ALB produce 502 instead of 504?
A malformed or reset backend response can yield 502. A target timeout can yield 504. Use ALB logs, timestamps and backend traces to distinguish them.

### 17. What distinguishes an ALB from an NLB?
Choose ALB for HTTP routing by path or host. Choose NLB for transport-level needs such as TCP or UDP. Confirm protocol and address requirements.

### 18. Can two overlapping office and VPC ranges be connected directly?
Ambiguous routes break reachability. Prefer renumbering, or design controlled translation or a service-specific endpoint. Test both directions.

### 19. Why can one browser see an old endpoint?
Compare resolver caches, record TTL, connection reuse and local overrides. Verify the resolved address before assuming deployment failure.

### 20. When does a CDN cache create risk?
Personalized content can leak if cached under a shared key. Disable shared caching for private responses or isolate by validated identity and test two users.


## 13   AWS compute, storage and resilience

### Practice set 5   /   Questions 21 to 25

### 21. A new EC2 instance never becomes ready. Where do you start?
Check instance status, launch template version and cloud-init logs. Verify package access, service startup and the target health path.

### 22. The root volume grew but df did not. Why?
Compare disk, partition, LVM and filesystem sizes. Determine which layer still needs expansion and confirm backup before changing it.

### 23. An instance was terminated. Will the EBS data survive?
Check each attachment's delete-on-termination setting and snapshot inventory. Avoid assuming all disks share the root disk's lifecycle.

### 24. How do you handle a Spot interruption?
Use interruption notices to drain or checkpoint tasks. Make retries idempotent and retain sufficient stable capacity for critical work.

### 25. CPU stays low but queues grow. What do you scale on?
Inspect age, backlog per worker and downstream saturation. Add workers only if the dependency can sustain more concurrency.


## 14   AWS compute, storage and resilience

### Practice set 6   /   Questions 26 to 30

### 26. S3 storage costs rise after deletion. Why?
Look for noncurrent versions, incomplete multipart uploads and retention rules. Review lifecycle effects before expiring protected copies.

### 27. A database runs out of connections. First step?
Compare active sessions with replica count times pool size. Find leaks and slow transactions, then cap concurrency and verify recovery.

### 28. A Lambda retries the same event. How do you prevent double writes?
Use a stable event key and an atomic conditional write. Acknowledge only after the durable change and record duplicates separately.

### 29. A queue keeps returning one bad message. What now?
Inspect receive counts, visibility timeout and errors. Isolate poison messages with a dead-letter queue. Fix and replay a controlled sample.

### 30. A recovery plan says 30 minutes. How do you prove it?
Time a clean restore through DNS, secrets, data integrity and user transactions. Record bottlenecks and compare with the agreed recovery objective.


## 15   Terraform, CI/CD and GitOps

### Practice set 7   /   Questions 31 to 35

### 31. Terraform wants to replace the production database. Proceed?
Pause. Identify the replacement attribute, provider change or resource rename. Review migration and recovery before any apply.

### 32. A Terraform run failed midway. What next?
Compare real inventory to state and inspect the failed resource. Generate a fresh plan after correcting the cause. Do not rerun blindly.

### 33. How do you adopt an existing resource?
Write matching configuration, identify the resource address and import into the correct state under review. Check for unexpected changes in the next plan.

### 34. An emergency edit caused drift. What do you do?
Determine whether the change should persist. Codify an approved fix or revert the drift through a reviewed plan. Preserve the incident record.

### 35. A state lock blocks a release. What is safe?
Identify the owner and active job. Wait for a valid operation. Use the documented recovery process only for a confirmed stale lock.


## 16   Terraform, CI/CD and GitOps

### Practice set 8   /   Questions 36 to 40

### 36. Jenkins passes locally but fails in CI. How do you narrow it down?
Compare tool versions, service account, filesystem permissions and clean checkout paths. Reproduce in the same agent image with sanitized inputs.

### 37. How do you prevent two pipelines racing?
Serialize deployments per environment, isolate build workspaces and check the intended revision before promotion. Avoid canceling a live migration halfway.

### 38. How do you prove staging and production use the same artifact?
Compare the deployed image digests and build provenance. Promote the tested digest without rebuilding from a mutable tag.

### 39. Blue-green or canary for a risky change?
Blue-green permits a traffic switch between complete environments. Canary limits initial exposure. Both require compatible data and a tested recovery path.

### 40. Why does an emergency Kubernetes patch disappear?
A reconciler may restore Git's desired state. Inspect controller events, then record the approved correction in the authoritative repository.


## 17   Containers, Kubernetes and observability

### Practice set 9   /   Questions 41 to 45

### 41. A pod is Pending. First evidence?
Inspect scheduling events for resource requests, taints, affinity and volume binding. Compare with allocatable node capacity.

### 42. An image pull fails on new nodes only. Why?
Compare registry access, node credentials, DNS, CPU architecture and cached images. Verify a fresh pull using the approved identity.

### 43. How do you investigate CrashLoopBackOff?
Read previous container logs and termination reason. Check startup command, configuration, probes and memory before changing restart behaviour.

### 44. Why can an application restart during a slow boot?
An aggressive liveness probe may fire too early. Measure startup and configure a startup probe while retaining meaningful readiness checks.

### 45. The Service has no backends. What is your sequence?
Compare the selector with pod labels and readiness. Inspect EndpointSlices and namespace, then verify targetPort against the actual listener.


## 18   Containers, Kubernetes and observability

### Practice set 10   /   Questions 46 to 50

### 46. Why might a horizontal autoscaler show unknown CPU?
Check the metrics API, sample availability and CPU requests for relevant containers. Verify the scaling target before adjusting thresholds.

### 47. Can a disruption budget prevent an AZ outage?
No. It influences permitted voluntary evictions. Spread replicas across zones, maintain spare capacity and test failure recovery.

### 48. Logs show no obvious errors but p99 doubled. Where next?
Trace slow requests by dependency and release. Compare queue time, DNS, database waits and retries. Averages can hide a slow tail.

### 49. What is a bad metrics label?
Request IDs create unbounded time series. Use bounded labels like route templates and status classes. Put individual IDs in logs or traces.

### 50. A deployment is healthy but customers report stale results. Why?
Trace an affected record across cache, database replicas and response path. Compare timestamps and validate after cache or consistency changes.


## 19   SRE, platform engineering and cloud operations

### Practice set 11   /   Questions 51 to 55

### 51. When should an alert page a human?
Page for significant user impact or rapid budget burn requiring immediate action. Route slower issues to tickets with a clear owner.

### 52. What belongs in an incident handover?
State impact, timeline, evidence, current mitigation, remaining risks, owner and next check. Distinguish findings from hypotheses.

### 53. How do you calculate availability from requests?
Divide successful eligible requests by all eligible requests. Define exclusions and window beforehand and monitor low-volume periods separately.

### 54. A team wants a self-service platform. Where do you begin?
Pick a frequent developer task and measure waiting time. Ship a documented template with tests, safe defaults and feedback. Track success and adoption.

### 55. How do you evaluate AI-generated incident advice?
Redact inputs, request competing explanations, check commands against documentation and test in isolation. Keep approval for consequential changes.


## 20   SRE, platform engineering and cloud operations

### Practice set 12   /   Questions 56 to 60

### 56. How would you process an EKS update event?
Filter relevant events in EventBridge, deduplicate notifications and correlate with cluster state and application errors. Avoid automatically rolling back on every event.

### 57. How do you plan a Kubernetes minor upgrade?
Check provider support, deprecated APIs, add-ons, node compatibility and backups. Test a nonproduction cluster and plan workload recovery before rollout.

### 58. What carries over from AWS to Azure or Google Cloud?
Identity, routing, immutable builds, observability and recovery principles transfer. Verify each cloud's network scope, policy evaluation and service limits.

### 59. How do you cut costs without hurting reliability?
Start with measured idle resources, retention and transfer patterns. Make one reversible change, then compare spend and service objectives.

### 60. How do you present a lab honestly in an interview?
Name the simulated environment, fault, evidence and result. State what remains unverified in production, such as actual failover time or IAM enforcement.


## 21   Research notes and further reading
Public examples reviewed on 25 December 2026. Use the community banks for additional prompts. Use provider documentation for product behaviour. The job pages are examples of expectations and can change or close.

### Role descriptions
Bosch Global Software Technologies, AWS DevOps Support

https://jobs.smartrecruiters.com/BoschGroup/744000168222449
Nitor Infotech, Senior DevOps Software Engineer, Pune

https://jobs.smartrecruiters.com/nitorinfotech1/743999672856238
Talent Anywhere, DevOps Specialist

https://jobs.smartrecruiters.com/talentanywhere1/743999738477294

### Community interview collections

https://github.com/Techikrish/devops-cloud-interview-scenarios

https://github.com/rohitg00/devops-interview-questions

### Updates and research

https://kubernetes.io/releases/

https://aws.amazon.com/about-aws/whats-new/2026/12/amazon-eks-event-notifications-eventbridge/

https://dora.dev/research/2025/dora-report/

### Practice references

https://developer.hashicorp.com/terraform/cli/commands/validate

https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/

https://learn.microsoft.com/azure/architecture/aws-professional/compute

https://docs.cloud.google.com/compute/docs/overview
