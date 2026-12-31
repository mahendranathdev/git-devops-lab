# 3 · EC2 Auto Scaling | Control the number of web servers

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

Use [the VPC lab](AWS-VPC-CONSOLE-LAB.md) in Mumbai. Its original two subnets share one zone. If you did not keep the second public subnet from the load balancer exercise, add lab-public-b, for example 10.20.3.0/24 if unused, in a **different zone** from lab-public. Associate both public subnets with lab-public-rt. Verify 0.0.0.0/0 points to the attached internet gateway.

For this disposable lab, enable automatic public IPv4 assignment on both dedicated lab subnets so Ubuntu can install packages. Record the previous settings. Do not change shared subnets. Public IPv4 is billable once assigned. The hosts accept no direct inbound internet traffic. No NAT gateway is needed here.

Create web-lab-sg in this VPC. Start with no inbound rules and default outbound access for package downloads. Only the optional ALB integration needs an inbound rule. No SSH rule or private key is required.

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

**Stop here to avoid launching billable instances.** Delete the empty lab group and template if finished, or continue to the paid exercise.

## 4. Optional paid capacity test

1. Edit only web-lab-asg. Set desired to 1. Check Activity for a successful launch and Instance management for InService. This state alone does not prove Nginx started.
2. Set desired to 2. Record the instance IDs and zones. Look for two InService servers. This is manual scaling.
3. Set desired back to 1 and observe one termination. Do not assume which server will remain.
4. For automatic scaling, open Automatic scaling → Create dynamic scaling policy → Target tracking. Preview Average CPU utilization, 50% target and 300 seconds warmup. Use minimum 1 and maximum 2 if enabling this test. Policy alarms can cost money.
5. With one busy server and sustained CPU above target, the group may request a second server. Observe Activity and CloudWatch, allowing time for metrics and warmup. A brief CPU spike need not cause scaling. Do not force load on an existing production service.

### Prove that replacement and scaling differ

Use only a group dedicated to this exercise with disposable stateless servers. Skip this step if you cannot afford replacement capacity. Remove dynamic policies and scheduled actions from the lab group first. Keep minimum 0, desired 1, maximum 2.

1. Record the one InService instance ID and the group's desired capacity. Check that the root volume has delete on termination and contains no data you need.
2. In EC2 Auto Scaling Groups → Instance management, select the lab instance. If using the terminate action, **do not decrement desired capacity**. If unsure, skip the action and predict the result.
3. Watch Activity for a termination and a new launch. Compare the old and new IDs. After recovery, desired capacity should still be one. A replacement can cost money.
4. Now edit desired capacity to zero. Wait for zero instances. The group should not replace the last server when no policy or scheduled action raises demand.

| Action | Desired | Expected settled result |
|---|---:|---|
| Start empty | 0 | No instances |
| Scale out manually | 2 | Two running instances |
| Scale in | 1 | One running instance |
| Replace that instance | 1 | Different instance ID |
| Shut down the lab fleet | 0 | No instances |

### Optional integration with the load balancer

This repeats paid parts of the [ALB practical](AWS-ALB-CONSOLE-LAB.md). Use its two public subnets, security rules and listener, but skip the two standalone launches. Create an empty instance target group on port 80 with /health. Permit port 80 on the template's web-lab-sg only from the ALB security group.

1. Open web-lab-asg → Integrations → Load balancing → Edit. Attach the existing target group in the same VPC and save.
2. Set desired capacity to two with no dynamic policy active. Confirm two InService instances, then separately check two Healthy targets. Verify the ALB DNS endpoint using the earlier curl loop.
3. Set desired to one. Watch draining in the target group and termination in group Activity. Compare this with manual deregistration in the ALB practical.
4. EC2 health checks do not probe Nginx. Only after both the script and health path work should you consider turning on Elastic Load Balancing health checks for the group. Set a grace period long enough for measured startup. A broken health endpoint can cause repeated replacement.
5. To finish, delete the dedicated ALB, detach the target group and delete it. Complete the group cleanup below and remove any cross-references between the two lab security groups before deleting them.

**Practice record:** Note the action, time in UTC, desired and actual counts, time to InService, time to Healthy if applicable, failure reason and final resource count. Keep sensitive IDs out of public notes.

## 5. Troubleshoot and stop

- Launch failure: Read Activity for quota, subnet capacity, architecture or permission errors.
- InService but HTTP fails: Check package access, user data, the web security group and target health. EC2 checks alone do not test HTTP.
- An instance returns after manual termination: The group is maintaining desired capacity.
- Remove any lab dynamic or scheduled policy first. Set minimum and desired to zero and verify all lab instances terminate. Delete the group, template and unused lab security group if finished. Restore subnet settings and check for leftover volumes and public IPs.

**Interview check:** A server fails while desired capacity is two. Replacing it restores capacity. Increasing desired capacity to three is scale-out.

## Interview revision

1. What is horizontal scaling? Adding or removing servers.
2. What is vertical scaling? Changing the capacity of one server.
3. What does the launch template store? Versioned launch settings such as AMI, instance type, security groups and user data.
4. Does a new template version update running hosts? Existing instances need replacement or refresh.
5. What is minimum capacity? The group's lower bound.
6. What is desired capacity? The amount of capacity the group aims to maintain.
7. What is maximum capacity? The usual upper bound for scaling activity.
8. What is scale-out? Raising capacity to serve demand.
9. What is scale-in? Reducing capacity when demand falls.
10. Why does a terminated server return? The desired count still requires a replacement.
11. What is target tracking? A policy adjusts capacity to keep a metric near its target.
12. Why can CPU tracking stall at zero? There is no running instance to publish CPU.
13. What is scheduled scaling? Changing capacity at a planned time.
14. What is warmup? Time for new capacity to stabilize before contributing normally to scaling calculations.
15. What does the health grace period protect? Starting instances from premature health-based replacement.
16. Does InService mean HTTP is ready? Verify application health separately.
17. Why avoid local session state? A replacement server may lose it.
18. Where do you find launch errors? In the scaling group's Activity history.
19. How do you test without a load balancer? Change desired capacity and check counts and activity.
20. Does deleting an ALB stop the group? No. Clean up each resource separately.

[Previous: Application Load Balancer](AWS-ALB-CONSOLE-LAB.md) · [CloudWatch](AWS-CLOUDWATCH-CONSOLE-LAB.md) · [AWS target tracking](https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-scaling-target-tracking.html) · [AWS guide](https://docs.aws.amazon.com/autoscaling/ec2/userguide/what-is-amazon-ec2-auto-scaling.html)
