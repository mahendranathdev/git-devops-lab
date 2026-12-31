# 1 · CloudWatch | Read EC2 metrics and investigate a spike

**Time:** 15 minutes. **Cost boundary:** Use an existing lab instance or historical graphs in Mumbai. Default EC2 basic monitoring metrics have no extra fee. Running EC2, disks and public IPs can still incur charges. Skip optional features if you want no new billable resources. Check [CloudWatch pricing](https://aws.amazon.com/cloudwatch/pricing/) and your account credits.

```mermaid
flowchart TD
  E[EC2 instance] --> M[CloudWatch metrics]
  M --> G[Graphs for diagnosis]
  M --> A[Optional threshold alarm]
  A --> S[Optional SNS email]
```

## Read-only lab

1. In Mumbai, open EC2 → Instances. If Test.1 still exists, select it and open **Monitoring**. Otherwise use an existing lab instance. Do not start one solely for this exercise.
2. Open CloudWatch → Metrics → All metrics → EC2 → Per-Instance Metrics. Filter by instance ID. Set the range to three hours when the instance was active, or widen it if needed.
3. In Graphed metrics select a five-minute period. Use the following statistics. Keep different units on separate graphs.

| Metric | Statistic | Question |
|---|---|---|
| CPUUtilization | Average | Was CPU consistently busy? |
| NetworkIn and NetworkOut | Sum | How many bytes moved during each interval? |
| StatusCheckFailed | Maximum | Did a status check fail at any point? |

4. Pick the busiest interval. Write down its timezone, start time, CPU average and bytes sent. Convert NetworkOut to average Mbps using bytes × 8 / 300 / 1,000,000. For 75,000,000 bytes the answer is 2 Mbps.
5. If already logged into the same Linux host, take a current sample. These commands do not generate artificial load.

```bash
date -u
uptime
free -h
df -hT
ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head
```

**Expected result:** Identify one five-minute interval and explain the difference between a historical average and a current sample. Guest memory and filesystem usage usually need an agent or custom metrics. Missing data does not mean zero.

## Optional alarm walkthrough

Alarm metrics, dashboards, log ingestion, retention, detailed monitoring and notifications can generate charges. Preview the settings and cancel before creation for a read-only exercise.

1. Open Alarms → Create alarm → Select metric. Choose your instance's CPUUtilization, Average, five minutes.
2. Choose a static threshold above 70%, two of three datapoints. Treat missing data as missing. This example is for learning, not a production recommendation.
3. Preview an SNS email action for the ALARM state. If testing delivery with an approved lab address, confirm the subscription. Otherwise cancel the wizard.
4. Predict the outcome for 74%, 66%, 78%. Two points breach the threshold, so the alarm should enter ALARM given these three complete samples. A transition can trigger the configured action.

## Diagnose and clean up

- Empty graph? Verify Region, instance ID, time range, instance state and metric period.
- CPU high with normal network traffic? Compare process CPU and scheduled tasks. A graph alone cannot identify the process.
- No email? Check alarm state changes, enabled actions and subscription confirmation.
- Delete only alarms, subscriptions and topics created solely for this exercise. Never remove alarms managed by another scaling policy.

**Interview check:** Why might a healthy EC2 status graph coexist with a broken website? Infrastructure checks can pass even when the application returns HTTP errors. Add a separate application health check.

[Next lab: EC2 Auto Scaling](AWS-AUTO-SCALING-CONSOLE-LAB.md) · [AWS monitoring guide](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/cloudwatch-metrics-basic-detailed.html)
