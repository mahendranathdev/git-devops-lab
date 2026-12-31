# 10 · Cost control and IAM security

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Find potential leftover costs, set an alert and review access without changing production. A low-cost design starts before creating resources.

```mermaid
flowchart TD
 A[Billing and usage] --> B[Group by service]
 B --> C[Check Region and resource]
 C --> D[Confirm owner and dependencies]
 D --> E[Document or clean up approved labs]
```

## Offline calculation

Fictional practice rates in USD, not a price quote. Two hosts run for three hours at 0.02 each per hour. One test gateway runs three hours at 0.05 per hour and processes 2 GB at 0.04 per GB. Compute = 0.12, gateway = 0.15 + 0.08. Total = 0.35 before other charges. If the gateway stays on for 24 hours with the same traffic, the total becomes 1.40. Identify the idle time responsible for the difference.

## Billing review

1. With approved billing access, open Billing and Cost Management → Bills. Review current month by service, expanding Regions. If available, use Cost Explorer daily granularity grouped by Service. Compare the previous seven days with the prior week. Consider gross usage, credits and taxes separately. Billing data is delayed.
2. Budgets → Create budget → Cost budget. Preview a monthly recurring budget in the supported billing currency with an amount you can afford. Set actual alerts at 50%, 80% and 100% plus an optional forecast at 100%. Use your own verified email. Check terms before saving. Skip actions, reports and paid add-ons. A notification is not a spending cap.
3. Record a private inventory. For each item capture owner, Region, creation date, dependency, cost category and intended deletion time. Check all active Regions, plus global resources.

| Check | Why it matters | Safe next step |
|---|---|---|
| EC2 and Auto Scaling | Manual termination may trigger replacement | Inspect desired capacity and scaling policies |
| EBS, snapshots and backups | Stored data outlives compute | Confirm recovery need and owner |
| NAT, ALB and public IPv4 | Idle network infrastructure can cost money | Check routes, DNS and use before removal |
| RDS and EFS | Storage, backups and compute | Separate restored lab copies from sources |
| CloudWatch, Config and CloudTrail | Retention and recording can accumulate costs | Preserve required audit evidence |
| EKS and ECS | Empty clusters or desired tasks may remain | Inspect controllers, nodes and dependent resources |
| Route 53 and CloudFront | Zones, plans and usage can persist | Check delegation, subscriptions and origins |

## IAM review

The console screenshot showed root access. For daily labs use a limited identity with temporary credentials. Verify root MFA and avoid root access keys. Never change an active recovery method without confirming replacement access.

1. Review your sandbox role's effective access. Separate inventory read permissions from deploy permissions. Note IAM policies, resource policies, permission boundaries and organization controls.
2. Inspect one disposable S3 bucket. Verify Block Public Access and encryption. Inspect one lab security group for administrative ports open to unrestricted IPv4 or IPv6 sources. Record findings before proposing changes.
3. For each finding write the intended access, current exposure, smallest correction and verification test. Do not change shared access, disable audit trails or remove backups as a cost shortcut.

**Pass:** Identify the largest cost driver, explain one remaining charge after shutdown and write one least-privilege improvement. No resource deletion is part of this review. Retain a useful alert or remove only the optional lab budget after review.

[Pricing calculator](https://calculator.aws/) · [AWS pricing](https://aws.amazon.com/pricing/)

## Interview practice

1. **Does a budget stop charges?** Notifications do not enforce a hard cap.
2. **What is actual spend?** Cost already recorded.
3. **What is a forecast?** Estimated future spend.
4. **Why can billing lag?** Usage must be collected and processed.
5. **Why use cost tags?** To attribute usage after activation and processing.
6. **Why check all Regions?** Resources may exist outside the current console Region.
7. **Why inspect global services?** They can generate charges independently.
8. **Does EC2 stop remove EBS?** No.
9. **Does zero traffic mean zero cost?** Provisioned resources may have time-based charges.
10. **Why protect backups?** They may be required for recovery.
11. **What is least privilege?** Grant only required access for the required time.
12. **Why use MFA?** It adds another authentication factor.
13. **Why avoid daily root use?** Root has broad account authority.
14. **Why use roles?** They provide scoped temporary access.
15. **What is explicit deny?** An applicable deny overrides an allow.
16. **What is a boundary?** A limit on permissions available through identity policies.
17. **What does an SCP do?** Limits possible permissions in affected member accounts.
18. **Does encryption replace access control?** No.
19. **Why review IPv6 separately?** IPv4 restrictions do not automatically restrict IPv6.
20. **What proves cleanup?** Resource checks followed by later billing review.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-create.html) · [AWS guide 2](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)

[Lab 9](AWS-CLI-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 11](AWS-CAPSTONE-PRACTICAL.md)
