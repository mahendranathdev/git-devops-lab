# Day 14 · System design and mock interview

[Previous day](DAY-13-SECURITY-DR.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Design reference](AWS-SYSTEM-DESIGN.md) · [Interview practice](#20-interview-questions) · [Timed incident drill](#timed-incident-drill)

## Architecture and operating principles

```mermaid
flowchart TD
U[Client] --> A[ALB]
A --> X[API zone A]
A --> Y[API zone B]
X --> R[RDS]
Y --> R
X --> Q[SQS]
Y --> Q
Q --> W[Export worker]
W --> S[S3]
```

API Gateway handles HTTP entry, routing and authorization. Lambda runs code in response to events. Every concurrent execution consumes capacity. Size timeouts and retries around downstream limits. Reused execution environments can cache clients, but durable state belongs in external storage.

SQS buffers requests for the export worker. Store a stable job ID and acknowledge a message only after durable completion. Retry transient faults with backoff and move repeated failures to a dead-letter queue. Use SNS to fan out completion notifications when multiple consumers need the result.

Use Cost Explorer to group spend by service, Region and usage type. Add owner and environment tags, budgets and anomaly notifications. Compare on-demand flexibility, commitments for predictable baseline usage and Spot for interruption-tolerant work. A budget alert is not a hard spending ceiling.

Site-to-Site VPN provides encrypted tunnels over IP. Direct Connect provides dedicated connectivity. Design encryption separately where required. Transit Gateway connects multiple networks through routing domains. Route 53 Resolver endpoints and forwarding rules support hybrid DNS. Organizations groups accounts and applies guardrails.

Compare a managed model API such as Bedrock, managed hosting through SageMaker and self-managed GPU nodes on EC2 or EKS. Decide based on model availability, data requirements, throughput, latency, operational effort and cost.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Size for one-zone failure

```bash
python3 - <<'PY'
from math import ceil
for utilization in (1.0,0.7):
    per_zone=ceil(200/(75*utilization))
    print(per_zone, "per zone", 2*per_zone, "total")
PY
```

At full measured throughput the minimum is six total. Targeting 70 percent capacity under failure raises it to eight. Verify the database can meet demand.

### 2. Estimate queue recovery

```bash
python3 - <<'PY'
for workers in (20,30,50):
    net=workers-30
    print("throughput",workers,"drain seconds",12000/net if net>0 else "no recovery")
PY
```

Here the variable workers represents aggregate completions per second. With 30 arrivals per second only the 50-per-second case drains the backlog, in 600 seconds.

### 3. Present the failure and recovery

```bash
python3 07-AWS/cloud-drill.py
```

Give a three-minute explanation covering request flow, the injected failure, evidence of recovery, residual risks and the next validation step.

## Production troubleshooting

**A zone fails during deployment** · Pause promotion, check remaining capacity, restore healthy replicas and verify the database endpoint before resuming.

**Duplicate export requests create duplicate charges** · Use an idempotency key and atomic result storage. Acknowledge work after durable completion and test duplicate delivery.

## Applied scenario

Start with users, traffic, peak load, latency, availability, data retention, cost and recovery requirements. Choose the simplest architecture meeting them. Describe request flow, release flow and failure recovery separately.

- [ ] **Practical task** • Use the [eight design examples](AWS-SYSTEM-DESIGN.md). Draw an issue API for 200 requests per second, with each task tested at 75 requests per second. Require survival of one AZ failure across two zones. Include a database, report storage and monitoring.



**Incident practice** • A zone fails during a rollout. Pause the rollout, measure remaining healthy capacity and dependency health, then restore service while preserving rollback options. Check synthetic requests and update the incident timeline.

## 20 interview questions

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

11. **How do you start a design interview?** Clarify traffic, latency, critical data, budget and failure targets before choosing products.

12. **Why keep API replicas stateless?** Any healthy replica can accept a request and replacements need less recovery work.

13. **Why limit concurrent requests?** Prevent saturation of downstream pools and bound resource use.

14. **How do you handle duplicate submissions?** Use idempotency keys and atomic durable recording of outcomes.

15. **When is a second Region justified?** When recovery, latency or residency requirements warrant the added replication and operational burden.

16. **How do you estimate queue recovery?** Divide backlog by successful processing rate minus incoming rate when that difference is positive.

17. **What makes an architecture observable?** User-facing indicators, dependency telemetry, deployment history and actionable alerts.

18. **How should retries behave?** Bound retries, use backoff and jitter and ensure repeated operations are safe.

19. **When avoid Kubernetes?** When a simpler managed runtime meets requirements and operational overhead is unjustified.

20. **How do you close the interview?** Summarize trade-offs, remaining risks, failure recovery and what you would measure first.


## Timed incident drill

**Five minutes · Simulated production incident · No AWS account required**

Your issue tracker runs behind an Application Load Balancer (ALB) in two Availability Zones. At 10:05 a release finishes. By 10:08 users can open the homepage but cannot reliably submit issues. A teammate suggests doubling the number of API replicas.

| Evidence | Before release | After release |
| --- | ---: | ---: |
| POST /issues failures per 1,000 submissions | 2 | 180 |
| ALB healthy targets | 6 of 6 | 6 of 6 |
| HTTPCode_ELB_5XX_Count per minute | 0 | 0 |
| HTTPCode_Target_5XX_Count per minute | 2 | 180 |
| API replicas × workers per replica × pool limit per worker | 6 × 2 × 10 | 6 × 2 × 25 |
| Observed API database connections | 95 | 229 |

The database allows 260 connections. Other clients need 30. Each worker owns a separate pool with no overflow. The health check serves a static response. API logs show connection acquisition timeouts.

**Answer aloud before opening the explanation.** Spend one minute describing impact, two minutes diagnosing the failure, one minute choosing a mitigation and one minute explaining how you would confirm recovery.

<details>
<summary>Model answers and scoring · one point per question</summary>

1. **What is the impact?** Submission failures rose from 0.2% to 18%. Pause further rollout and tell responders which operation is affected. Avoid blanket retries because a timed-out write may already have committed.
2. **Which layer returned the errors?** The targets returned 5xx responses. A static health check can still pass. Compare request IDs in ALB and application logs to confirm the affected route and release.
3. **Does the arithmetic support the hypothesis?** The API budget is 260 − 30 = 230 connections. Potential demand rose from 120 to 300. The observed 229 is close to the budget. Pool limits are ceilings. Verify actual sessions by client, slow queries and lock waits before declaring a root cause.
4. **Would you double replicas?** That raises potential demand to 600. Check whether the previous pool setting can be restored safely. If compatible, use a controlled rollback with limited overlap between old and new workers. Watch connections during replacement.
5. **How do you prove recovery?** Check submission success, latency, acquisition timeouts and connection headroom under comparable traffic. Verify one authorized test submission produces exactly one stored issue. Add a deployment check for total pool capacity including rollout overlap.

</details>

**Second round** · If the database must also keep 50 connections free for emergencies, what is the largest equal pool limit across 12 workers? Calculate it before checking.

<details>
<summary>Capacity answer</summary>

(260 − 30 − 50) ÷ 12 = 15 per worker at steady state. With one extra two-worker replica during rollout, the ceiling drops to 12 per worker because 180 ÷ 14 rounds down. Load-test before choosing a working limit.

</details>

[AWS reference for ALB metric definitions](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-cloudwatch-metrics.html)
