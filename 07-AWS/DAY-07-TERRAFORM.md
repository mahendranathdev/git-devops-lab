# Day 7 · Terraform foundations

[Previous day](DAY-06-DNS-RDS.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-08-TERRAFORM-STATE.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
I[Subnet inputs] --> V{Valid and unique?}
V -->|No| X[Reject plan]
V -->|Yes| C[cidrsubnet]
C --> O[Six subnet outputs]
```

Infrastructure as code makes a network or service reproducible. Terraform providers communicate with APIs, modules bundle resources, variables accept inputs and outputs expose results. State connects configuration addresses to real objects. Protect it with encryption, access controls, versioning and locking where supported. CloudFormation manages AWS resources as stacks and provides change sets for review.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Read the configuration

```bash
terraform version
cat 07-AWS/network/main.tf
```

Find the required version and the input map. Identify where duplicate subnet indices are rejected.

### 2. Check the local exercise

```bash
terraform -chdir=07-AWS/network init -backend=false
terraform -chdir=07-AWS/network fmt -check
terraform -chdir=07-AWS/network validate
terraform -chdir=07-AWS/network plan
```

This sample uses no AWS provider. Expect six addresses and no cloud resources. Validation alone does not exercise every runtime variable value.

### 3. Confirm the calculation independently

```bash
python3 - <<'PY'
import ipaddress
net=ipaddress.ip_network("10.20.0.0/16")
print(list(net.subnets(new_prefix=24))[11])
PY
```

The eleventh index, counting from zero, is 10.20.11.0/24. Compare it with app_a in the Terraform output.

## Production troubleshooting

**Invalid index** · A /16 split into /24s offers 256 indices from 0 to 255. Reject 256, negative values and fractions.

**Formatting check fails** · Run terraform fmt on a practice copy and inspect git diff before committing. Whitespace fixes do not prove operational correctness.

## Applied scenario

Terraform compares declared resources, recorded state and provider observations to produce a plan. The repository exercise uses only variables and a CIDR function. It does not deploy AWS resources.

- [ ] **Practical task** • Read [main.tf](network/main.tf). Run `terraform -chdir=07-AWS/network init -backend=false`, then `terraform -chdir=07-AWS/network validate` and `terraform -chdir=07-AWS/network plan`. Match the six calculated addresses to Day 2.

```bash
# Expect input validation to reject the duplicate 1
terraform -chdir=07-AWS/network plan -var='subnet_numbers={public_a=1,public_b=1,app_a=11,app_b=12,db_a=21,db_b=22}'
```

**Incident practice** • A proposed subnet overlaps another. Reproduce with the invalid plan below. Expect a validation failure before any resources are created. Restore unique numbers and repeat.

## 20 interview questions

1. **What is HCL?** Terraform's configuration language for describing values and infrastructure.

2. **What does init do?** Prepares the working directory, dependencies and configured backend unless disabled.

3. **Does validate test AWS access?** No. It checks configuration consistency and syntax.

4. **Does plan normally deploy infrastructure?** No. It proposes operations. Providers may still read live resources.

5. **What does cidrsubnet do here?** It adds eight prefix bits to /16 and chooses a /24 by index.

6. **Why validate inputs?** Catch duplicates or out-of-range values before deployment.

7. **What is a variable?** An input that lets callers supply configuration values.

8. **What is an output?** A named result exposed by a configuration.

9. **Why use a module?** Package a repeatable design with defined inputs and outputs.

10. **Does the sample create a subnet?** No. It computes address strings. A provider resource would be needed to create real subnets.

11. **What is a provider?** A plugin that interacts with resource APIs and exposes resources and data sources.

12. **Resource versus data source?** A resource manages an object's lifecycle. A data source reads information.

13. **What is a local value?** A named expression reused inside the module.

14. **What creates dependency order?** References usually imply dependencies. Use explicit dependencies for necessary hidden relationships.

15. **Why use for_each?** Stable meaningful keys reduce changes caused by reordering a list.

16. **Why use fmt in CI?** It checks a consistent style and keeps diffs easier to review.

17. **What is an unknown value in a plan?** A result the provider cannot determine until a later operation.

18. **How do you select environment inputs?** Use reviewed input files or pipeline variables and verify account and state scope.

19. **What makes a module interface useful?** Clear input types, validation, outputs and documented assumptions.

20. **How do you prove idempotence?** Run the same plan after a successful deployment and investigate any unexpected changes.
