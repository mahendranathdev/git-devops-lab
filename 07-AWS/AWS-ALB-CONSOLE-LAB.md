# 3 · Application Load Balancer | Route HTTP requests across two zones

**Cost warning:** An ALB accrues charges while running, even with no requests. Each partial running hour counts as a full hour. Capacity units, public IPv4 addresses, EC2, EBS and traffic can add costs. Check [ELB pricing](https://aws.amazon.com/elasticloadbalancing/pricing/) and [VPC pricing](https://aws.amazon.com/vpc/pricing/). Credits depend on your account.

**No-deployment exercise:** Read the diagram, identify both security group rules and predict the test results. Leave the group at zero and stop before creating a load balancer. The live exercise below is optional and billable.

```mermaid
flowchart TD
    C[Your laptop] -->|HTTP 80| L[ALB listener]
    L -->|Default forward rule| T[Instance target group]
    T --> A[Ubuntu web server in zone A]
    T --> B[Ubuntu web server in zone B]
    G[Auto Scaling group] -->|Registers instances| T
```

The load balancer distributes requests. Auto Scaling controls the fleet size. CloudWatch measures what happens.

## 1. Check prerequisites

Use the [Auto Scaling lab](AWS-AUTO-SCALING-CONSOLE-LAB.md) with web-lab-asg, its Nginx template and the two public subnets in Mumbai. Confirm different zones, internet gateway routes and enough free IPs. Use /24 lab subnets with at least eight free addresses each. Do not use the original single-zone VPC layout unchanged.

Create alb-lab-sg in the lab VPC. Configure the following rules. Keep the web group's existing outbound package access.

| Group | Direction | TCP port | Peer |
|---|---|---|---|
| alb-lab-sg | Inbound | 80 | Your current public IPv4 /32 |
| alb-lab-sg | Outbound | 80 | web-lab-sg |
| web-lab-sg | Inbound | 80 | alb-lab-sg |

Replace the default outbound allow-all rule only on this new ALB group if restricting egress. Use plain HTTP solely for disposable test responses. Use HTTPS with a certificate for real traffic.

## 2. Create the target group and listener

1. EC2 → Target Groups → Create target group. Select **Instances**, name web-lab-tg, HTTP port 80, IPv4 and the lab VPC. Set the HTTP health path to /health and success code to 200. Skip manual registration. The scaling group will register its own servers.
2. **Paid step:** EC2 → Load Balancers → Create → Application Load Balancer. Name it web-lab-alb. Choose internet-facing, IPv4 and the lab VPC. Map one public subnet in each of the two zones. Select only alb-lab-sg.
3. Set listener HTTP 80 to forward to web-lab-tg. Review, create and wait for Active. Copy the DNS name.
4. Open web-lab-asg → Integrations or Load balancing → Edit. Attach the existing target group web-lab-tg. For a predictable test, remove any lab scaling policy, set minimum 0, maximum 2 and desired 2. This launches billable servers if needed.
5. Wait for two InService instances and two **Healthy** targets. Inspect individual health reasons if either fails. Leave Auto Scaling on EC2 health checks during initial setup to avoid repeated replacement of misconfigured hosts.

## 3. Verify from your laptop

In Bash, paste only the ALB DNS hostname when prompted. Use the same network allowed by alb-lab-sg.

```bash
read -rp "ALB DNS hostname: " ALB
curl -fsS --max-time 8 "http://$ALB/health"
for i in {1..12}; do
  curl -fsS --max-time 8 "http://$ALB/"
done | sort | uniq -c
```

Expect **ok** and normally two different hostnames. Counts need not be equal. Confirm both targets are healthy even if a small sample shows only one. In CloudWatch → Metrics → ApplicationELB inspect RequestCount (Sum), HealthyHostCount and TargetResponseTime after traffic arrives.

**Scale-in test:** Set desired to 1. Observe one target draining, then repeat the requests. After deregistration, expect one healthy hostname. The ALB DNS name stays the same.

## 4. Troubleshoot by symptom

| Symptom | Check |
|---|---|
| Timeout | Client public IP /32, listener, public subnet routes and security groups |
| HTTP 503 | Target group attached to the correct listener, registered targets and enabled zones |
| Health check timeout | ALB outbound and web inbound TCP 80, Nginx startup and package download access |
| Health check 404 | Exact /health path and Nginx document root |
| Repeated replacements | Check scaling activity, grace period and application readiness before enabling ELB health checks |

**Interview check:** If every registered target is unhealthy, can requests still reach them? Yes. An ALB can fail open when all targets are unhealthy. Investigate health reasons directly.

## 5. End the paid lab

1. Delete only web-lab-alb and confirm removal. Scaling to zero alone leaves the ALB billable.
2. Remove lab scaling policies and scheduled actions. Set minimum and desired to zero. Confirm termination, detach web-lab-tg and delete the disposable group.
3. Delete the unused target group and launch template. Remove mutual security group references before deleting the lab groups.
4. Restore subnet settings. Check EC2, EBS, public IPs, NAT gateways and alarms in Mumbai. Keep shared infrastructure intact. Billing reports may lag.

[CloudWatch practical](AWS-CLOUDWATCH-CONSOLE-LAB.md) · [AWS ALB guide](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/application-load-balancers.html) · [Health checks](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-health-checks.html)
