# Day 13 · Security and disaster recovery

[Previous day](DAY-12-MONITORING.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-14-SYSTEM-DESIGN.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
F[Incident] --> C[Contain and preserve evidence]
C --> B[Select clean recovery point]
B --> R[Restore in isolation]
R --> V{Data valid?}
V -->|No| B
V -->|Yes| T[Controlled cutover]
```

KMS controls use of encryption keys. Secrets Manager stores secret values and supports rotation. Parameter Store holds configuration and can store encrypted values. WAF evaluates web requests. GuardDuty provides threat findings. AWS Config records supported configuration changes and evaluates configured rules.

RPO is tolerable data loss measured in time. RTO is tolerable recovery time. Compare backup and restore, pilot light, warm standby and active-active approaches by cost and tested recovery. Replication can copy a bad deletion.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Verify authorized environment

```bash
date -u
git status --short
```

Use synthetic records for the local restore. Never include customer data or secrets in a portfolio.

### 2. Calculate measured recovery

```bash
python3 - <<'PY'
from datetime import datetime
t=lambda s: datetime.strptime(s,"%H:%M")
print("RPO observed loss",t("10:00")-t("09:42"))
print("Recovery duration",t("10:35")-t("10:00"))
PY
```

The last record is 18 minutes old and the service takes 35 minutes to restore. Use full dated timestamps for real incidents crossing midnight.

### 3. Rehearse authorization checks

```bash
bash 07-AWS/floci-iam-lab.sh
```

On the local Docker lab with AWS CLI, verify one successful read and three expected denials. Then follow the file restore exercise below. These checks cover separate controls.

## Production troubleshooting

**Secret rotation causes errors** · Review version labels and cache refresh. Verify newly established connections and revoke old credentials according to the incident plan.

**Restore cannot decrypt** · Check the recovery account's key permissions, Region and backup encryption dependencies. Validate access before the next scheduled test.

## Applied scenario

Separate human, deployment and runtime permissions. Protect keys and logs, manage secrets outside images and review access regularly. A recovery plan must include keys, network paths, dependencies and owners as well as the data.

- [ ] **Practical task** • Classify the application secrets, identify callers that need each one and sketch a rotation sequence. Run the local file restore below. Then design a database restore into an isolated network and decide how to validate actual queries.

```bash
(
  set -eu
  d=$(mktemp -d)
  trap 'rm -f "$d/original" "$d/copy" "$d/restored"; rmdir "$d"' EXIT
  printf 'issue 101\n' > "$d/original"
  cp "$d/original" "$d/copy"
  cp "$d/copy" "$d/restored"
  cmp "$d/original" "$d/restored"
  echo 'PASS: file content restored'
)
```

**Incident practice** • An accidental deletion replicated to the standby. Preserve evidence, isolate affected writes, identify the last valid recovery point and restore separately. Validate record counts and application behavior before controlled cutover.

## 20 interview questions

1. **How should humans access AWS?** Prefer federation, temporary sessions and MFA.

2. **How do you respond to a leaked key?** Contain it immediately, investigate activity and sessions, restore access safely and clean up exposed copies.

3. **Why can a secret read fail after rotation?** The application may cache credentials or lack permission on the new key or secret version.

4. **Why use KMS?** Control encryption key usage and authorization. Check key policy as well as identity access.

5. **What does WAF inspect?** Supported web requests. It does not replace network or identity controls.

6. **RPO versus RTO?** RPO limits tolerable data loss in time. RTO limits recovery duration.

7. **Failure 10:00, restore 10:35, last record 09:42?** 35 minutes to restore and 18 minutes of data loss.

8. **Does that meet 60-minute RTO and 15-minute RPO?** Recovery time meets target. Data loss exceeds target by three minutes.

9. **Why test restores?** A backup can be unreadable, incomplete, too slow or missing required keys.

10. **Why isolate backup access?** Reduce the chance that the same compromised identity can damage both production and recovery copies.

11. **What is least privilege?** Grant only the actions and resources required under appropriate conditions.

12. **Why separate backup accounts?** A compromised workload should have limited ability to damage recovery points.

13. **Why might a restore fail despite a valid snapshot?** Missing key access, capacity, incompatible settings or network dependencies.

14. **How do you test a recovery plan safely?** Restore into isolated infrastructure and disable outbound side effects.

15. **Warm standby versus pilot light?** Warm standby runs a reduced functional stack. Pilot light keeps essential components ready for expansion.

16. **What does immutability protect?** Configured retention can prevent alteration or deletion during its protected period.

17. **How do you investigate a security group change?** Review management events, affected resources, principal and approved change record.

18. **What does GuardDuty provide?** Threat findings requiring investigation and response.

19. **Why preserve incident evidence?** It supports timeline reconstruction, containment decisions and follow-up.

20. **Who approves disaster failback?** The designated recovery owner under the runbook after consistency and stability checks.
