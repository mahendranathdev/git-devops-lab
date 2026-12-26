# Day 8 · Terraform state and safe changes

[Previous day](DAY-07-TERRAFORM.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-09-JENKINS.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
P[Proposed change] --> S[Read state and configuration]
S --> D{Unexpected replacement?}
D -->|Yes| H[Pause and investigate]
D -->|No| A[Review and approve]
```

Infrastructure as code makes a network or service reproducible. Terraform providers communicate with APIs, modules bundle resources, variables accept inputs and outputs expose results. State connects configuration addresses to real objects. Protect it with encryption, access controls, versioning and locking where supported. CloudFormation manages AWS resources as stacks and provides change sets for review.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Create isolated local state

```bash
scratch=$(mktemp -d)
cp 07-AWS/network/main.tf "$scratch/"
terraform -chdir="$scratch" init -backend=false
terraform -chdir="$scratch" apply -auto-approve
```

Use only the supplied output-only main.tf. It has no provider or resources. This creates local outputs in a new directory. Never use automatic approval against production.

### 2. Compare intended and recorded results

```bash
terraform -chdir="$scratch" output subnets
terraform -chdir="$scratch" plan -var='subnet_numbers={public_a=1,public_b=2,app_a=11,app_b=13,db_a=21,db_b=22}'
terraform -chdir="$scratch" output subnets
```

The plan proposes app_b changing from 12 to 13, but the saved output remains at 12. No change was applied.

### 3. Check for an empty plan

```bash
terraform -chdir="$scratch" plan -detailed-exitcode
echo "$?"
echo "$scratch"
```

The original configuration should return zero. Exit 2 means changes and 1 means error. Inspect the printed temporary directory and remove only your local exercise files when finished.

## Production troubleshooting

**Lock acquisition fails** · Identify the active writer, workspace and lock metadata. Wait for a legitimate run. Never clear a lock to bypass another operator.

**Wrong backend selected** · Stop before changing resources. Compare backend key, environment, account and known resource IDs. Restore the intended context and review a fresh plan.

## Applied scenario

State maps Terraform addresses to provider objects. Restrict access, protect state versions and coordinate writers with backend locking where supported. A state file or saved plan can contain sensitive values.

- [ ] **Practical task** • In a disposable copy of the network exercise change subnet index 12 to 13 and run plan. Identify the changed CIDR. Explain which live application routes, allow lists and workloads would need review if a real subnet changed.



**Incident practice** • A pipeline wants to replace a production database. Stop before applying. Check environment, account, state backend, resource rename, immutable attribute changes and backups. Use reviewed migration steps and compare the next plan.

## 20 interview questions

1. **What is drift?** A difference between actual infrastructure and intended configuration.

2. **Why use remote state?** Teams need a shared, access-controlled source of resource mappings.

3. **Why lock state?** Prevent concurrent writers from corrupting shared state.

4. **When is force-unlock appropriate?** Only after proving the owning operation is gone and verifying the lock identity.

5. **Does sensitive remove data from state?** No. It mainly controls presentation. Protect the stored data.

6. **What does import do?** Associates an existing object with a Terraform address. Reconcile configuration before applying changes.

7. **How do you rename safely?** Use an appropriate moved block and check the plan for unintended replacement.

8. **What is a saved plan?** A reviewable set of proposed operations that should be protected like sensitive state.

9. **Why pin provider versions?** Reduce unexpected changes and separately review upgrades.

10. **How do you roll back?** Review a corrective configuration and fresh plan. Restoring state alone does not restore destroyed data.

11. **Why avoid editing state JSON?** Manual edits can break object mappings or lose metadata. Prefer reviewed Terraform operations.

12. **Does a workspace guarantee isolation?** Separate state alone does not enforce account or credential boundaries.

13. **What is a backend?** The mechanism Terraform uses to store state and potentially coordinate operations.

14. **Why check the account before planning?** Correct configuration with wrong credentials can target an unintended environment.

15. **What does refresh-only show?** How recorded state and outputs would change to match observed remote objects.

16. **Why avoid routine targeted plans?** They can omit related changes and hide overall drift.

17. **How do you treat a stale plan?** Regenerate against current state and obtain fresh review.

18. **Can create-before-destroy always work?** No. Unique names, quotas or incompatible dependencies can prevent coexistence.

19. **What is prevent_destroy for?** It blocks certain destructive plans while configured. It is not a backup.

20. **How do you respond to a failed apply?** Inspect completed operations, current state and provider errors. Replan before retrying.
