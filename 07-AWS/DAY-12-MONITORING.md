# Day 12 · Monitoring, logging and SRE

[Previous day](DAY-11-KUBERNETES.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-13-SECURITY-DR.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
U[User request] --> A[API]
A --> L[Logs]
A --> T[Traces]
A --> M[Metrics]
M --> P[Alert]
T --> D[Dependency timing]
```

CloudWatch collects metrics and logs and evaluates alarms. CloudTrail records supported API activity. Prometheus stores time-series metrics. Grafana visualizes data from sources. Track traffic, error rate, latency and saturation alongside deployment markers. Avoid using request IDs as metric labels. Keep them in logs or traces.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Observe a user-visible failure

```bash
python3 07-AWS/cloud-drill.py
```

Record the root status and issue status for each version. Explain which signal a simple port check misses.

### 2. Compute error budget remaining

```bash
python3 - <<'PY'
total=100000
allowed=total//1000
for errors in (40,100,130):
    print(errors, "failures:", allowed-errors, "remaining")
PY
```

A negative remaining budget means the objective has been exceeded. These examples use a 99.9 percent objective for a fixed request count.

### 3. Inspect real monitoring only if authorized

```bash
aws --profile lab-readonly --region ap-south-1 sts get-caller-identity
aws --profile lab-readonly --region ap-south-1 cloudwatch describe-alarms --state-value ALARM --query 'MetricAlarms[].AlarmName'
```

Optional sandbox checks. No alarms in ALARM does not establish that you have coverage. Verify metric dimensions, recent samples and notification routing.

## Production troubleshooting

**Dashboards appear green during an outage** · Check scope, data freshness, missing data rules and whether the probe exercises a real business operation.

**Alert storm after a dependency fails** · Group related symptoms, establish the earliest failing dependency and retain the customer impact signal.

## Applied scenario

Use CloudWatch for AWS metrics and logs, CloudTrail for recorded API activity, Prometheus for time-series metrics and Grafana for visualization. Use traces for latency across dependencies. Correlate with revision and timestamp.

- [ ] **Practical task** • Run `python3 07-AWS/cloud-drill.py`. Compare the root endpoint and issue lookup during v2. Write one synthetic check for issue content and one alert for elevated error ratio with a minimum request count.



**Incident practice** • CPU is low but users report slowness. Compare p95 latency by route and dependency. Check database connection waits, DNS, downstream calls and queue age. Verify the same customer operation after mitigation.

## 20 interview questions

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

11. **What is an error budget?** The failure allowance implied by the SLO over a window.

12. **What does burn rate mean?** How quickly the budget is being consumed relative to its sustainable rate.

13. **Counter versus gauge?** A counter accumulates events subject to resets. A gauge represents a current value.

14. **How should you handle missing metrics?** Distinguish missing telemetry from zero activity using heartbeat and collection health.

15. **What does tracing add?** It shows how request time is distributed across spans and dependencies.

16. **Why correlate releases with alerts?** It narrows the investigation window while still requiring evidence of causation.

17. **When should you suppress an alert?** During a known condition with an owner, expiry and alternative impact visibility.

18. **How do logs become expensive?** High ingestion volume, long retention and repeated broad queries.

19. **How do you verify recovery?** Repeat the failed transaction and confirm error rate and latency remain stable.

20. **What is the first incident update?** State impact, start time, evidence, current mitigation and next update time.
