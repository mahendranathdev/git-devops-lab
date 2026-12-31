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

## Build a dashboard and test a notification (optional, potentially billable)

1. CloudWatch → Dashboards → Create dashboard. Name it lab-ec2-observe. Choose a line widget, EC2 metrics and the same instance ID. Graph CPUUtilization as Average with a five-minute period.
2. Add a second widget for NetworkIn and NetworkOut using Sum, then a number widget for StatusCheckFailed using Maximum. Save once. Set the time range to three hours and compare it with the original Monitoring tab using the same timezone.
3. For an email test, select SNS in the same Region. Create a Standard topic lab-cpu-mail and a subscription using Email and your own address. Confirm the link from AWS and check that the subscription is confirmed. Do not use a team distribution list.
4. Use the alarm wizard above, name it lab-cpu-high and select that topic for the ALARM state. Do not attach EC2 stop, terminate or scaling actions. Check the alarm history for evaluation and notification status.
5. To test delivery without stressing the server, publish a short test message directly to the lab SNS topic. Receiving it proves the subscription works. It does not prove a threshold breach occurred. For an end-to-end test on a disposable, actively reporting instance, use a separate email-only alarm with CPU Average greater than or equal to 0 for one five-minute period. Check its transition to ALARM, action history and inbox, then delete that test alarm.

## Investigate logs (optional, query charges may apply)

EC2 does not automatically upload application files. If no test log group exists, use the local alternative below. Otherwise open CloudWatch → Logs Insights, select one authorized test group, choose the last 15 minutes and run this Logs Insights QL query. Scanned volume affects cost. A small row limit alone does not cap it.

```text
fields @timestamp, @message
| filter @message like /(?i)(error|timeout|failed)/
| stats count(*) as matchingEvents by bin(5m)
```

Each row counts matching events in one time bucket. Empty results can mean no matches, missing ingestion or a time mismatch. Remove the filter briefly within the same small window to confirm that events exist. Never commit raw private logs.

**Linux alternative** on an authorized systemd host:

```bash
journalctl --since "15 minutes ago" --utc --no-pager | grep -Ei 'error|timeout|failed' | tail -n 20
```

## Incident exercise

Suppose CPU rises from 15% to 88%, NetworkIn stays flat, status checks remain zero and a scheduled job starts at the same time. Compare the job's duration with CPU recovery and inspect its process usage. A matching timestamp suggests a hypothesis, not proof. Record the next check before restarting anything.

**Practice record:** Region, UTC interval, metric and statistic, peak value, suspected cause, evidence, next check and cleanup status. For a no-deployment exercise use the example numbers and label them simulated.

## Diagnose and clean up

Delete the lab dashboard and test alarms. Remove the dedicated SNS subscription and topic after the exercise. Leave existing log groups and instance settings untouched.

- Empty graph? Verify Region, instance ID, time range, instance state and metric period.
- CPU high with normal network traffic? Compare process CPU and scheduled tasks. A graph alone cannot identify the process.
- No email? Check alarm state changes, enabled actions and subscription confirmation.
- Delete only alarms, subscriptions and topics created solely for this exercise. Never remove alarms managed by another scaling policy.

**Interview check:** Why might a healthy EC2 status graph coexist with a broken website? Infrastructure checks can pass even when the application returns HTTP errors. Add a separate application health check.

## Interview revision

1. What is a namespace? A grouping such as AWS/EC2.
2. What is a dimension? A label such as InstanceId identifying a metric series.
3. What is a period? The time window for each aggregated point.
4. Why Average for CPU? It summarizes utilization during that period.
5. Why Sum for NetworkOut? It totals bytes sent in the period.
6. Why Maximum for failed checks? A single failure remains visible.
7. What does a missing point mean? No sample was available.
8. What is detailed EC2 monitoring? One-minute reporting for supported metrics, potentially billable.
9. Does EC2 CPU show memory pressure? No. Use guest measurements.
10. How do you collect RAM use? Configure an agent or custom metric.
11. What are the alarm states? OK, ALARM and INSUFFICIENT_DATA.
12. What does two of three mean? Two evaluated points must breach.
13. What does SNS do? Delivers notifications to subscribers.
14. Why no email? Check confirmation, state transition and action history.
15. What is a dashboard? A saved collection of monitoring widgets.
16. Why use UTC? To align evidence across systems.
17. What is a log stream? A sequence of events from a source.
18. How do you reduce query cost? Narrow the time range and log groups.
19. What does p95 latency mean? About 95% of samples are at or below it.
20. How do you verify recovery? Repeat the user-facing test and check metrics over time.

[Next: Application Load Balancer](AWS-ALB-CONSOLE-LAB.md) · [Alarms](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html) · [Logs Insights](https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/CWL_QuerySyntax.html) · [AWS monitoring guide](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/cloudwatch-metrics-basic-detailed.html)
