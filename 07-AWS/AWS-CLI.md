# AWS commands you should remember

[Back to the AWS handbook](AWS-HANDBOOK.md) · [What if you forget a command during an interview?](#what-if-you-forget-a-command-during-an-interview)

Start with the task. Say what you want to find, choose the service, then choose the operation. For example, to find which groups a user belongs to, use `aws iam list-groups-for-user --user-name mahendranath`.

**Practice locally.** These examples use standard AWS CLI syntax. For your existing Floci lab, replace the first word `aws` with your `floci` Bash function after checking that it points to `http://127.0.0.1:4566`. Run `floci sts get-caller-identity` first. A function that forces the test credentials on every call will keep using the emulator's root identity, even after you export role credentials.

## How much AWS CLI should you learn?

For now, remember these **10 essential commands**. Practice one at a time and explain what you expect to see.

```bash
aws sts get-caller-identity
aws iam list-users
aws iam list-roles
aws s3 ls
aws s3 cp
aws ec2 describe-instances
aws ec2 describe-vpcs
aws ec2 describe-security-groups
aws eks list-clusters
aws logs describe-log-groups
```

**Practice tip:** `aws s3 cp` needs a source and a destination. To preview an upload without transferring data, use `aws s3 cp test.txt s3://devops-practice/ --dryrun` with an existing local file.

## 20 commands for DevOps interviews

Cover the command column and try to recall each operation from the task. Commands 7 and 8 can change data. The examples use `--dryrun` to preview transfers. Replace the sample paths and bucket with your own lab resources.

| # | Task | AWS CLI command |
|---|---|---|
| 1 | Identify the account and active user or role | `aws sts get-caller-identity` |
| 2 | List IAM users | `aws iam list-users` |
| 3 | List IAM roles | `aws iam list-roles` |
| 4 | List IAM groups | `aws iam list-groups` |
| 5 | List customer-managed policies | `aws iam list-policies --scope Local` |
| 6 | List S3 buckets | `aws s3 ls` |
| 7 | Preview uploading one file | `aws s3 cp file.txt s3://devops-practice/ --dryrun` |
| 8 | Preview syncing a directory | `aws s3 sync ./data/ s3://devops-practice/data/ --dryrun` |
| 9 | Find EC2 instances and their states | `aws ec2 describe-instances` |
| 10 | Inspect EBS volumes and attachments | `aws ec2 describe-volumes` |
| 11 | List VPCs and their address ranges | `aws ec2 describe-vpcs` |
| 12 | Find subnets and Availability Zones | `aws ec2 describe-subnets` |
| 13 | Review security group rules | `aws ec2 describe-security-groups` |
| 14 | Inspect routes and subnet associations | `aws ec2 describe-route-tables` |
| 15 | List Application, Network and Gateway Load Balancers | `aws elbv2 describe-load-balancers` |
| 16 | Check RDS instance status and endpoints | `aws rds describe-db-instances` |
| 17 | List EKS cluster names | `aws eks list-clusters` |
| 18 | List ECS cluster ARNs | `aws ecs list-clusters` |
| 19 | Find CloudWatch log groups | `aws logs describe-log-groups` |
| 20 | Check CloudWatch alarm states | `aws cloudwatch describe-alarms` |

**Memory tip.** IAM often uses `list-*`, EC2 often uses `describe-*`, and high-level S3 commands use familiar verbs such as `ls`, `cp` and `sync`. For IAM users, the command is `aws iam list-users`. The shorthand `aws iam ls` is invalid.

## What if you forget a command during an interview?

Explain the check first. If the interviewer allows documentation, use the CLI help to confirm the spelling, required parameters and expected output. If help is unavailable, describe the operation and what you would check in the result.

> “I want to confirm which groups this user belongs to. I know IAM has a lookup by username. I’d check the exact operation in CLI help, run the read-only lookup and verify that DevOps-Team appears in the result.”

### Find the syntax in three steps

```bash
aws help
aws iam help
aws iam list-groups-for-user help
```

1. **Find the service.** The first command shows the CLI overview and available services.
2. **Find the operation.** In the IAM help pager, type `/list-groups` and press Enter to search if your pager supports it. Press `q` to exit.
3. **Check the parameters.** The operation help shows the required `--user-name` option and examples. For a user creation question, try `aws iam create-user help` to review syntax without creating anything.

### Practice both directions in Floci

**Question 1. Which groups does Akash belong to?** Start with the username.

```bash
floci iam list-groups-for-user --user-name akash \
  --query 'Groups[].GroupName' --output table
```

**Question 2. Who belongs to DevOps-Team?** Start with the group name.

```bash
floci iam get-group --group-name DevOps-Team \
  --query 'Users[].UserName' --output table
```

Based on your lab results, expect the first table to include `DevOps-Team` and the second to include both `akash` and `mahendranath`. Membership alone does not establish S3 access. To investigate permissions, check the group's attached and inline policies and verify the identity making the S3 request.

[Official AWS CLI command reference](https://docs.aws.amazon.com/cli/latest/reference/) · [IAM and STS interview notes](AWS-IAM.md#20-interview-questions)
