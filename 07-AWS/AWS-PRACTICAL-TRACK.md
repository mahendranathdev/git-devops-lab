# AWS practical track | After Route 53 and RDS

[Route 53](AWS-ROUTE53-CONSOLE-LAB.md) · [RDS PostgreSQL](AWS-RDS-CONSOLE-LAB.md) · [VPC setup](AWS-VPC-CONSOLE-LAB.md) · [CloudWatch](AWS-CLOUDWATCH-CONSOLE-LAB.md)

Start with EFS. Each guide has a diagram, a practical exercise, verification, troubleshooting, cleanup guidance and 20 interview questions. The first ten cover the remaining AWS topics. The last guide combines them with Jenkins, Docker and Terraform.

## Pick your session

Use one hour on work nights. Spend 10 minutes reading, 30 practicing, 10 checking results and 10 cleaning up. For longer deployments use a Sunday session and allow extra time for cleanup. Do not leave paid resources running between sessions. Review [cost and security](AWS-COST-SECURITY-PRACTICAL.md) before any paid exercise and [CLI login](AWS-CLI-PRACTICAL.md) before running AWS commands.

| Order | Guide | Start without AWS deployment | Completion evidence |
|---|---|---|---|
| 1 | [EFS shared Linux storage](AWS-EFS-PRACTICAL.md) | Docker volume | Read a second client’s reply through the same mounted filesystem |
| 2 | [CloudFront with a private S3 origin](AWS-CLOUDFRONT-PRACTICAL.md) | Cache prediction | Compare denied S3 access with a successful cached HTTPS response |
| 3 | [Lambda and EventBridge Scheduler](AWS-LAMBDA-EVENTBRIDGE-PRACTICAL.md) | Python handler | Verify a scheduled marker separately from a manual invocation |
| 4 | [SNS fan-out and SQS queues](AWS-SNS-SQS-PRACTICAL.md) | Message flow prediction | Demonstrate independent queues and a failed item reaching a DLQ |
| 5 | [CloudTrail and AWS Config](AWS-CLOUDTRAIL-CONFIG-PRACTICAL.md) | Incident fixture | Match an API request with a recorded state change |
| 6 | [Systems Manager and Secrets Manager](AWS-SSM-SECRETS-PRACTICAL.md) | Access matrix | Separate configuration, secret metadata and session access |
| 7 | [ECR and ECS on Fargate](AWS-ECR-ECS-PRACTICAL.md) | Local HTTP container | Verify the deployed digest, health probe and logs |
| 8 | [EKS and Kubernetes](AWS-EKS-PRACTICAL.md) | Local kind cluster | Recover from a failed readiness rollout on kind |
| 9 | [AWS CLI and Bash automation](AWS-CLI-PRACTICAL.md) | JSON fixture | Compare filtered counts and test a wrong-account guard |
| 10 | [Cost control and IAM security](AWS-COST-SECURITY-PRACTICAL.md) | Cost worksheet | Explain a leftover charge and document a permission improvement |
| 11 | [DevOps project · Release and rollback](AWS-CAPSTONE-PRACTICAL.md) | Local smoke test | Prove a failed test blocks release and verify rollback |

## Before starting

- Use a disposable account or authorized sandbox role. Confirm identity, Region and scope before each change. For regional examples use Mumbai. CloudFront is global.
- Check [AWS prices](https://aws.amazon.com/pricing/), applicable credits and dependencies. Reading these notes creates no infrastructure. Real services, requests, compute, storage, logs, network paths and public addresses can cost money. Budgets alert after usage. They do not cap spending.
- Use separate working directories, Bash and synthetic data. Read code before executing. Stop on unexpected errors. Never paste real private keys, production endpoints, customer data, secrets, state or raw logs into Git.
- Run local exercises first. A diagram or local simulation does not prove live AWS behavior. Label the method honestly.

## Copy into your private practice log

| Field | Your entry |
|---|---|
| Date, guide and method | Offline, local, read-only AWS or deployed sandbox |
| Expected result | One measurable prediction |
| Actual result | Redacted command output or observation |
| Failure and diagnosis | Symptom, evidence and next test |
| Cleanup | What was removed, retained and why |
| Interview practice | Score out of 20 and two questions to revisit |

**Finish line:** Explain one failure from each lab without reading the notes. For the project show a passing build, a deliberate failed check and a verified recovery. Mark any live steps you skipped.
