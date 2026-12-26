# Day 5 · Load balancing and Auto Scaling

[Previous day](DAY-04-STORAGE.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-06-DNS-RDS.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
C[Client] --> A[ALB listener]
A --> T[Target group]
T --> X[Healthy A]
T --> Y[Healthy B]
M[Demand metric] --> G[Auto Scaling group]
G --> X
G --> Y
```

An ALB uses HTTP rules for hosts and paths. An NLB handles transport-level traffic such as TCP and UDP. A listener accepts connections. A target group defines destinations and health checks. An Auto Scaling group manages minimum, desired and maximum capacity. Scaling needs time for boot and readiness.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Inspect a running lab service

```bash
ss -lnt
curl -sS --max-time 4 -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:18081/
```

Use the port of your local API. A connection failure means first check the process and bind address. A 404 means verify the path before blaming networking.

### 2. Calculate surviving capacity

```bash
python3 - <<'PY'
from math import ceil
for peak in (150,200,260):
    print(peak, "requests/s needs", ceil(peak/100), "targets per AZ for one-zone survival before margin")
PY
```

The result is 2, 2 and 3 respectively. At exactly 200 requests per second two surviving targets have no spare capacity.

### 3. Rehearse a misleading health check

```bash
python3 07-AWS/cloud-drill.py
```

Observe the root staying healthy while a dependency call fails. Define a lightweight readiness path and a separate end-to-end probe.

## Production troubleshooting

**Targets remain unhealthy** · Compare target port and listener protocol, health path, response matcher, SG source and startup duration. Test from an approved in-network client.

**Scale-out does not reduce latency** · Check the maximum size, launch failures, subnet capacity and database pool saturation. A larger fleet can worsen a constrained database.

## Applied scenario

A listener receives connections. Rules select a target group. Health checks determine target eligibility. An Auto Scaling group maintains capacity using a launch template and scaling policies. Plan enough spare capacity during updates.

- [ ] **Practical task** • Draw two AZs with two targets each. At 100 requests per second per target, calculate one-AZ capacity. Replay `python3 07-AWS/cloud-drill.py` to see why checking only / can miss a broken issue API. This simulates application behavior locally.



**Incident practice** • A deployment creates 502 responses. Identify whether the ALB or target generated them using logs. Check protocol mismatch, connection resets, malformed responses and the new revision. Drain or revert the faulty revision and verify a business request.

## 20 interview questions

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

11. **What is a listener?** A protocol and port on the load balancer that accepts connections and applies forwarding rules.

12. **How do you route two apps on one ALB?** Use host or path rules and separate target groups with correct priorities.

13. **What is a target health matcher?** The response codes considered successful. Match genuine readiness, not arbitrary server errors.

14. **Why can an apparently healthy ASG contain broken apps?** Compute checks may pass when the application fails. Configure appropriate health integration.

15. **What if desired equals maximum?** Further scale-out is constrained. Review quotas, subnet space and downstream capacity before raising it.

16. **What is target tracking?** A policy adjusting capacity to maintain a chosen metric near a target.

17. **What is health check grace time?** A window before Auto Scaling acts on certain health failures for a new instance.

18. **How do you distinguish ALB and app errors?** Compare ALB and target status codes in access logs and related metrics.

19. **Why would new targets fail only in one AZ?** Compare subnet routing, ACLs, AZ enablement and deployment versions.

20. **Why cap scaling?** Control cost and protect limited dependencies while preserving an escalation path.
