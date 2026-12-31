# 9 · AWS CLI and Bash automation

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Turn a manual EC2 review into a repeatable Bash report. Learn profiles, Region selection, JMESPath filtering and exit codes. This exercise never launches or changes an instance.

```mermaid
flowchart TD
 I[Temporary identity] --> C[CLI v2]
 C --> R[DescribeInstances]
 R --> F[Filter and format]
 F --> O[Private local report]
```

## Start offline

Save this sample as inventory.json in an empty directory. These are fictional records.

```json
[{"state":"running","zone":"ap-south-1b"},{"state":"stopped","zone":"ap-south-1a"},{"state":"running","zone":"ap-south-1b"}]
```

```bash
python3 - <<'PY'
import json
from collections import Counter
with open('inventory.json') as f:
    items = json.load(f)
print(Counter(x['zone'] for x in items if x['state'] == 'running'))
PY
```

Expect two running instances in ap-south-1b. Change the second record to running and repeat. Now two zones should appear.

## Authenticate for read-only AWS calls

Install AWS CLI v2 from AWS's supported distribution. Use a designated sandbox role with ec2:DescribeInstances. For an existing IAM Identity Center assignment, configure the approved start URL and SSO Region, select the assigned account and role, then name the profile lab. The SSO Region can differ from Mumbai. If your account uses another temporary credential workflow, use its approved profile instead. Never create root access keys.

```bash
aws --version
aws configure sso --profile lab
aws sso login --profile lab
export AWS_PROFILE=lab AWS_REGION=ap-south-1 AWS_PAGER=""
aws sts get-caller-identity
```

Privately compare the account and ARN with your sandbox. Stop on mismatch. Keep the environment in this shell for the other CLI labs. Run the next script with Bash, not source.

## Save as inventory.sh

```bash
#!/usr/bin/env bash
set -euo pipefail
umask 077
: "${AWS_PROFILE:?Set your approved sandbox profile first}"
: "${EXPECTED_ACCOUNT:?Set the expected sandbox account locally}"
region=ap-south-1
actual=$(aws sts get-caller-identity --query Account --output text --region "$region")
if [[ "$actual" != "$EXPECTED_ACCOUNT" ]]; then
  echo "Wrong account. No inventory collected." >&2
  exit 2
fi
report=$(mktemp)
trap 'rm -f -- "$report"' EXIT
aws ec2 describe-instances --region "$region" \
  --filters Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].{Zone:Placement.AvailabilityZone,Type:InstanceType,State:State.Name}' \
  --output json > "$report"
python3 - "$report" <<'PY'
from collections import Counter
import json, sys
with open(sys.argv[1]) as f:
    rows = json.load(f)
assert all(r['State'] == 'running' for r in rows)
print('Running:', len(rows))
for key, count in sorted(Counter((r['Zone'], r['Type']) for r in rows).items()):
    print(*key, count)
PY
```

```bash
read -rp 'Expected sandbox account number: ' EXPECTED_ACCOUNT
export EXPECTED_ACCOUNT
bash -n inventory.sh && bash inventory.sh
```

**Pass:** Compare Running with the Mumbai console using exactly the running filter. Zero is valid. To test the guard, run `EXPECTED_ACCOUNT=wrong bash inventory.sh` with valid credentials. Expect exit 2 before EC2 inventory. The script treats API failure differently from an empty result.

**Troubleshoot:** ExpiredToken suggests renewing the authorized session. AccessDenied requires checking the active principal and permission. Empty output suggests a Region or filter mismatch. Avoid disabling pagination or exposing debug logs. Read requests can generate audit records. Review relevant pricing before adding other APIs.

**Cleanup:** The trap removes the temporary report. Unset EXPECTED_ACCOUNT and AWS_PROFILE when done. Use your approved logout procedure when finished with other labs.

## Interview practice

1. **What is a profile?** A named configuration and credential source.
2. **Why prefer temporary credentials?** They expire automatically.
3. **What does STS identify?** The current caller and account.
4. **Why specify a Region?** To avoid querying the wrong regional resources.
5. **What is a server-side filter?** Criteria sent to the service.
6. **What does query do?** Applies JMESPath to the returned structure.
7. **Why JSON?** It preserves types and nesting.
8. **When use table?** For human inspection.
9. **What is pagination?** Splitting large responses across calls.
10. **Why keep pagination enabled?** To avoid incomplete reports.
11. **What does set -u do?** Fails on unset variable expansion.
12. **What is pipefail?** A pipeline can report failure of an earlier command.
13. **Why use umask 077?** To restrict permissions on new files.
14. **What does mktemp provide?** A unique temporary file.
15. **What does the EXIT trap do?** Runs cleanup at shell exit.
16. **What does exit code 2 mean here?** The account guard rejected the caller.
17. **What does an empty list prove?** No matches for this query and Region.
18. **How to debug expired access?** Renew the assigned session.
19. **Why use a read-only role?** To limit unintended changes.
20. **How to test the report?** Compare against known data and the console.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sso.html) · [AWS guide 2](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/view-cloudtrail-events-cli.html)

[Lab 8](AWS-EKS-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 10](AWS-COST-SECURITY-PRACTICAL.md)
