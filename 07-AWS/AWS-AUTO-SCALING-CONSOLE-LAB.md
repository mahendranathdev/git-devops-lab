# 2 · EC2 Auto Scaling | Control the number of web servers

**Time:** 20–30 minutes. [EC2 Auto Scaling](https://aws.amazon.com/ec2/autoscaling/pricing/) has no separate service fee. Instances, EBS, public IPv4, monitoring and traffic can incur charges. Start with zero capacity. Use a sandbox role and leave existing servers outside this group.

```mermaid
flowchart TD
  LT[Launch template] --> ASG[Auto Scaling group]
  CW[Average CPU] --> P[Optional target tracking]
  P --> ASG
  ASG --> A[Web server in zone A]
  ASG --> B[Web server in zone B]
```

## 1. Prepare the network

Use [the VPC lab](AWS-VPC-CONSOLE-LAB.md) in Mumbai. Its original two subnets share one zone. For the following load balancer lab, add lab-public-b, for example 10.20.3.0/24 if unused, in a **different zone** from lab-public. Associate both public subnets with lab-public-rt. Verify 0.0.0.0/0 points to the attached internet gateway.

For this disposable lab, enable automatic public IPv4 assignment on both dedicated lab subnets so Ubuntu can install packages. Record the previous settings. Do not change shared subnets. Public IPv4 is billable once assigned. The hosts accept no direct inbound internet traffic. No NAT gateway is needed here.

Create web-lab-sg in this VPC. Start with no inbound rules and default outbound access for package downloads. The next lab adds a single source group. No SSH rule or private key is required.

## 2. Define the launch template

EC2 → Launch Templates → Create launch template. Name it web-lab-lt. Select official Ubuntu Server 24.04 LTS x86-64, a compatible small On-Demand type and web-lab-sg. Leave subnet selection to the group. Use a small encrypted root volume with delete on termination. Keep detailed monitoring off. In Advanced details → User data paste:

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

Each server returns its hostname at / and a simple HTTP 200 response at /health. Never place keys or passwords in user data.

## 3. Practice without launching servers

EC2 → Auto Scaling Groups → Create. Name it web-lab-asg. Select the template version you just created, the lab VPC and both public subnets. Skip load balancing, scaling policies, notifications and optional monitoring. Use EC2 health checks. Set **minimum 0, desired 0, maximum 2**. Confirm the review page shows zero desired capacity before creating. If zero is unavailable, cancel rather than launching.

Verify Instance management is empty. Minimum is the floor, desired is the current target and maximum is the normal scaling ceiling. At zero, CPU target tracking has no running instance to supply a CPU signal.

**Stop here to avoid launching billable instances.** Delete the empty lab group and template if finished, or keep them for the next lab.

## 4. Optional paid capacity test

1. Edit only web-lab-asg. Set desired to 1. Check Activity for a successful launch and Instance management for InService. This state alone does not prove Nginx started.
2. Set desired to 2. Record the instance IDs and zones. Look for two InService servers. This is manual scaling.
3. Set desired back to 1 and observe one termination. Do not assume which server will remain.
4. For automatic scaling, open Automatic scaling → Create dynamic scaling policy → Target tracking. Preview Average CPU utilization, 50% target and 300 seconds warmup. Use minimum 1 and maximum 2 if enabling this test. Policy alarms can cost money.
5. With one busy server and sustained CPU above target, the group may request a second server. Observe Activity and CloudWatch, allowing time for metrics and warmup. A brief CPU spike need not cause scaling. Do not force load on an existing production service.

## 5. Troubleshoot and stop

- Launch failure: Read Activity for quota, subnet capacity, architecture or permission errors.
- InService but HTTP fails: Check package access, user data, the web security group and target health. EC2 checks alone do not test HTTP.
- An instance returns after manual termination: The group is maintaining desired capacity.
- Remove any lab dynamic or scheduled policy first. Set minimum and desired to zero and verify all lab instances terminate. Delete the group, template and unused lab security group if finished. Restore subnet settings and check for leftover volumes and public IPs.

**Interview check:** A server fails while desired capacity is two. Replacing it restores capacity. Increasing desired capacity to three is scale-out.

[Previous: CloudWatch](AWS-CLOUDWATCH-CONSOLE-LAB.md) · [Next: Application Load Balancer](AWS-ALB-CONSOLE-LAB.md) · [AWS guide](https://docs.aws.amazon.com/autoscaling/ec2/userguide/what-is-amazon-ec2-auto-scaling.html)
