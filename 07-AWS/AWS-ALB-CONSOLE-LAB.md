# 2 · Application Load Balancer | Route HTTP requests across two zones

**Cost warning:** An ALB accrues charges while running, even with no requests. Each partial running hour counts as a full hour. Capacity units, public IPv4 addresses, EC2, EBS and traffic can add costs. Check [ELB pricing](https://aws.amazon.com/elasticloadbalancing/pricing/) and [VPC pricing](https://aws.amazon.com/vpc/pricing/). Credits depend on your account.

**No-deployment exercise:** Read the diagram, identify both security group rules and predict the test results. Stop before creating any AWS resources. The live exercise below is optional and billable.

```mermaid
flowchart TD
    C[Your laptop] -->|HTTP 80| L[ALB listener]
    L -->|Default forward rule| T[Instance target group]
    T --> A[Ubuntu web server in zone A]
    T --> B[Ubuntu web server in zone B]
    L -.->|Health check /health| T
```

The load balancer distributes requests. Auto Scaling controls the fleet size. CloudWatch measures what happens.

## 1. Check prerequisites

Use the [VPC practical](AWS-VPC-CONSOLE-LAB.md) in Mumbai. The two original subnets are in the same zone. Keep lab-private private. Add lab-public-b in a different zone using an unused CIDR such as 10.20.3.0/24. Associate it with lab-public-rt. Both public subnets need 0.0.0.0/0 to the internet gateway. Check each has at least eight free addresses and a /27 or larger range. Record the subnet IDs. No Auto Scaling group is required.

Create web-lab-sg with no inbound access and default outbound access for package installation. Create alb-lab-sg in the lab VPC. Configure the following rules. Keep the web group's existing outbound package access.

| Group | Direction | TCP port | Peer |
|---|---|---|---|
| alb-lab-sg | Inbound | 80 | Your current public IPv4 /32 |
| alb-lab-sg | Outbound | 80 | web-lab-sg |
| web-lab-sg | Inbound | 80 | alb-lab-sg |

Replace the default outbound allow-all rule only on this new ALB group if restricting egress. Use plain HTTP solely for disposable test responses. Use HTTPS with a certificate for real traffic.

### Paid step: prepare two disposable targets

EC2 → Launch instance. Use official Ubuntu Server 24.04 LTS x86-64, a compatible small On-Demand instance, encrypted root disk with delete on termination and web-lab-sg only. Select lab-public and enable public IPv4 at launch for package downloads. No inbound SSH is needed. Under Advanced details → User data paste the following script.

```bash
#!/bin/bash
set -eu
export DEBIAN_FRONTEND=noninteractive
apt-get -o Acquire::Retries=3 update
apt-get -o Acquire::Retries=3 install -y nginx
printf 'web server %s\n' "$(hostname)" > /var/www/html/index.html
printf 'ok\n' > /var/www/html/health
systemctl enable --now nginx
curl -fsS http://localhost/health
```

Name the first host alb-web-a. Repeat with alb-web-b in lab-public-b using the same script. These are separate launches. Check both status checks and allow time for package installation. Public IPs provide outbound access for this lab. The security group restricts inbound HTTP to the ALB. Do not use production hosts or credentials.

## 2. Create the target group and listener

1. EC2 → Target Groups → Create target group. Select **Instances**, name web-lab-tg, HTTP port 80, IPv4 and the lab VPC. Set the HTTP health path to /health and success code to 200. Select alb-web-a and alb-web-b, choose Include as pending below, verify port 80 and create the group. Targets can show unused until associated with a listener.
2. **Paid step:** EC2 → Load Balancers → Create → Application Load Balancer. Name it web-lab-alb. Choose internet-facing, IPv4 and the lab VPC. Map one public subnet in each of the two zones. Select only alb-lab-sg.
3. Set listener HTTP 80 to forward to web-lab-tg. Review, create and wait for Active. Copy the DNS name.
4. In Target Groups → web-lab-tg → Targets, verify both instance IDs and zones. Wait for two Healthy targets. Open the health reason for any failing target before testing.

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

**Controlled routing test:** With both targets healthy, select only alb-web-b in the target group and deregister it. Wait for draining to finish, then repeat the curl loop. Only alb-web-a should answer. The deregistered instance still incurs charges. Register it again on port 80 and verify Healthy. This exercise changes routing without changing server count.

**Path rule exercise:** On this lab listener only, add a rule with an unused priority matching /maintenance and a fixed HTTP 200 text response of "lab maintenance". Test with the commands below. Expect the fixed message for the first path and the Nginx health response for the second. Remove the temporary rule afterward.

```bash
curl -fsS --max-time 8 "http://$ALB/maintenance"
curl -fsS --max-time 8 "http://$ALB/health"
```

**Record:** Target count, health reasons, observed hostnames before and after deregistration, rule priority and cleanup status. Avoid posting live hostnames or account details.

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

1. Delete only web-lab-alb and confirm removal. Terminating targets alone leaves the ALB billable.
2. Delete web-lab-tg after the listener is gone. Terminate only the two disposable standalone hosts. Verify termination and check for unattached volumes.
3. Remove mutual security group references and delete the lab groups after their interfaces disappear.
4. Keep the two lab subnets if continuing immediately. Otherwise remove only the network resources created for this exercise. Check Mumbai for unused IPv4 addresses and NAT gateways. Billing can lag.

## Interview revision

1. What does an ALB route? HTTP and HTTPS requests at layer 7.
2. What is a listener? A protocol and port with routing rules.
3. What is a target group? A set of registered backends with health settings.
4. What is the default action? The action when no other rule matches.
5. Which rule wins? The first match in ascending priority order.
6. Why two zones? To distribute service across separate failure domains.
7. What is a health check? A recurring probe against a configured path and port.
8. Why use /health? To test readiness without fetching a heavy page.
9. What does draining mean? Existing connections have time to complete during removal.
10. Does deregistration stop EC2 charges? No, the instance still runs.
11. How do you restrict direct HTTP? Allow the ALB security group as the target source.
12. Why use DNS? ALB addresses can change.
13. What is TLS termination? The listener handles the client TLS session.
14. What is path routing? Choosing an action based on a URL path.
15. What is host routing? Matching the request host name.
16. What is stickiness? Sending a client back to a particular target using cookies.
17. What can cause a 502? An invalid backend response or a reset connection.
18. What can cause a 504? A backend connection or response timeout.
19. How do you separate ALB and app errors? Compare HTTPCode_ELB_5XX_Count and HTTPCode_Target_5XX_Count.
20. Does an ALB launch more EC2 targets? No. Use Auto Scaling for capacity.

[Next: Auto Scaling](AWS-AUTO-SCALING-CONSOLE-LAB.md) · [AWS target registration](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-register-targets.html)

[CloudWatch practical](AWS-CLOUDWATCH-CONSOLE-LAB.md) · [AWS ALB guide](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/application-load-balancers.html) · [Health checks](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-health-checks.html)
