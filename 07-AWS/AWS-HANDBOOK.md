# AWS DevOps handbook

**14 days · 280 interview questions · 14 scenario drills**

This handbook follows one issue-tracking service from access control through deployment and recovery. Each day combines the lesson, practical commands, troubleshooting and interview practice. Use the links below to jump straight to a day or its questions.

[20 AWS CLI commands](AWS-CLI.md) · [What if you forget a command during an interview?](AWS-CLI.md#what-if-you-forget-a-command-during-an-interview)

## Course map

| Day | Lesson | Practice environment | Interview |
|---|---|---|---|
| 1 | [IAM and STS](#day-1) | Floci on 14566 | [20 answers](#interview-1) |
| 2 | [VPC networking](#day-2) | Floci on 14567 | [20 answers](#interview-2) |
| 3 | [EC2 and Linux](#day-3) | Floci on 14568 and a Linux VM | [20 answers](#interview-3) |
| 4 | [EBS, S3 and EFS](#day-4) | Linux and Floci on 4566 | [20 answers](#interview-4) |
| 5 | [Load balancing and Auto Scaling](#day-5) | Python 3 and local API | [20 answers](#interview-5) |
| 6 | [DNS, ACM and RDS](#day-6) | DNS tools, OpenSSL and Python 3 | [20 answers](#interview-6) |
| 7 | [Terraform foundations](#day-7) | Terraform 1.3 or newer | [20 answers](#interview-7) |
| 8 | [Terraform state](#day-8) | Terraform in a disposable directory | [20 answers](#interview-8) |
| 9 | [Jenkins and CI](#day-9) | Git, Python 3 and optional Jenkins | [20 answers](#interview-9) |
| 10 | [CI/CD, ECR and ECS](#day-10) | Local Docker and optional AWS sandbox | [20 answers](#interview-10) |
| 11 | [Kubernetes and EKS](#day-11) | Local kind or minikube cluster | [20 answers](#interview-11) |
| 12 | [Monitoring and SRE](#day-12) | Python 3 and optional CloudWatch | [20 answers](#interview-12) |
| 13 | [Security and disaster recovery](#day-13) | Python 3, local files and Floci | [20 answers](#interview-13) |
| 14 | [System design](#day-14) | Python 3 and a diagram | [20 answers](#interview-14) |

[IAM lab](floci-iam-lab.sh) · [VPC lab](floci-vpc-lab.sh) · [EC2 lab](floci-ec2-lab.sh) · [S3 lab](floci-s3-lab.sh) · [Rollback simulator](cloud-drill.py)

## How to study

1. **Read for 10 minutes.** Draw the day's diagram from memory. Explain what each arrow carries.
2. **Practise for 25 minutes.** Predict the result, run one block at a time and compare the output with your prediction. Take more time for setup as needed.
3. **Troubleshoot for 10 minutes.** Record the symptom, first useful observation, likely cause and how you would verify recovery.
4. **Speak for 15 minutes.** Try five questions without opening the answers. Review five more in each of your next three sessions. Score each answer from 0 to 2. Give yourself one point for the correct concept and one for a concrete example or verification step.

Use [the practice log](AWS-PRACTICE-LOG.md) to track results. Keep a private copy. GitHub checkboxes in a rendered Markdown document are a template. Record progress by editing your copy.

**Lab boundaries** • Start in the repository root. Use a dedicated practice VM. The first three Floci labs start disposable Docker containers on loopback. Day 4 expects a separate existing Floci AWS instance on 4566. EC2 mock mode simulates API state only. Run real cloud checks only with an approved sandbox profile. Do not paste the whole handbook into a shell. Skip steps that require tools or permissions you do not have. Keep keys, account identifiers, private hostnames and production logs out of public notes.

**Verification** • The local simulations illustrate specific behaviors. They cannot establish production network reachability, policy enforcement or disaster recovery readiness. Identify what you actually ran in your interview examples.

---

## Day 1

### IAM and STS

**Goal** • Read one report without granting access to other records.

**Keep as evidence** • Record the two caller identities in redacted form and explain the three denied requests.

[Original lesson](AWS-IAM.md) · [Interview questions](#interview-1) · [Course map](#course-map)

**Today's problem** • A reporting app needs to read a known file in S3. It must never upload reports, read private records or enumerate the bucket. How would you grant access and prove the restrictions work?

## 1. Understand the request

IAM means Identity and Access Management. Authentication establishes who sent a request. Authorization decides whether that identity may perform the requested operation. A valid login can still receive AccessDenied.

Think of a Linux service account reading a restricted file. In AWS the service can run with a role. Each API call is evaluated against permissions for an action, a resource and the request context. A local root shell does not grant AWS administrator rights.

| Term | Meaning | Example |
|---|---|---|
| Account root user | Special account identity for exceptional account tasks | Protect with MFA, avoid root access keys and use delegated access for routine work |
| IAM user | Persistent identity within one account | A legacy integration, or the simulated caller in this exercise |
| IAM group | Collection of IAM users inheriting policies | Analysts can be granted permission to request a reporting role |
| Role | Assumable identity with trust and permissions | ReportReader |
| Principal | Caller making the request | A user, a role session or an AWS service |
| STS | Security Token Service issues temporary credentials | AssumeRole returns a key ID, secret, session token and expiration |
| IAM Identity Center | Workforce access across accounts and applications | Employees sign in through federation and select an assigned account and permission set |
| ARN | Amazon Resource Name identifying a resource | `arn:aws:iam::123456789012:role/ReportReader` |
| MFA | Additional authentication factor | Protect employee sign-in and privileged access |

Use federation and temporary credentials for people. Use workload roles for applications. The local user key below exists only to demonstrate switching identities in a disposable emulator.

## 2. Trust and permissions answer different questions

```mermaid
sequenceDiagram
    participant U as ReaderLab
    participant S as STS
    participant I as Policy evaluation
    participant B as S3
    U->>S: Assume ReportReader
    S->>I: Check caller and role trust
    I-->>S: Allowed
    S-->>U: Temporary session
    U->>B: Read reports/101.txt with session
    B->>I: Check action and object ARN
    I-->>B: Allowed
    B-->>U: File contents
    U->>B: Upload reports/new.txt
    B-->>U: AccessDenied
```

A **trust policy** on a role says who can assume it and under which conditions. A **permissions policy** says what the resulting session can do. If STS succeeds but S3 refuses a read, start with the second decision.

| Policy component | How to read it |
|---|---|
| Version | Policy language version. Use `2012-10-17` for these examples. |
| Statement / Sid | One or more rules and an optional label for each rule |
| Effect | Allow grants matching access. Explicit Deny overrides a conflicting Allow. |
| Principal | Who is covered by a resource policy such as role trust. Omit it in an identity policy. |
| Action | API permission, for example `s3:GetObject` |
| Resource | The target ARN. The role itself is implicit in a role trust document. |
| Condition | Optional tests such as matching a tag, source endpoint, organization or OIDC claim |

**ARN exercise.** The bucket ARN is `arn:aws:s3:::example-bucket`. An object ARN is `arn:aws:s3:::example-bucket/reports/101.txt`. S3 bucket and object ARNs here omit Region and account. The slash is part of the object key. ListObjectsV2 needs `s3:ListBucket` on the bucket. GetObject needs `s3:GetObject` on the object. Knowing the exact key lets a caller read without listing.

### How a decision is made

```mermaid
flowchart TD
    A[Signed API request] --> B{Applicable explicit deny?}
    B -->|Yes| X[Explicit denial]
    B -->|No| C{Required grants present?}
    C -->|No| Y[Implicit denial]
    C -->|Yes| D{Applicable limits satisfied?}
    D -->|No| Y
    D -->|Yes| E[Allowed]
```

This is a diagnostic model for authenticated requests. Identity policies attach to users, groups and roles. Resource policies attach to resources such as buckets. In the same account an applicable resource grant can sometimes supply the allow independently. Permissions boundaries limit identity-based grants. Session policies restrict the assumed session. Organizations service control policies (SCPs) set limits for affected principals in member accounts. These limits do not themselves grant access. Resource grants to specific session ARNs have special evaluation rules. Check the AWS evaluation reference before assuming every policy intersects identically.

For ordinary cross-account role assumption, the source principal needs permission to call STS on the target role and the target role must trust the caller. In this same-account lab the trust names the user directly. That can suffice by itself, so the group grant illustrates delegation but the successful call alone does not prove the group was necessary.

## 3. Hands-on Floci exercise

**Requirements** • Linux or another Bash environment with Docker running, AWS CLI v2, Python 3, curl, grep and cmp. Use a lab machine with local Docker. Port 14566 must be free. The first run may download the Floci image. No AWS account or real keys are needed.

Floci normally accepts requests without enforcing IAM. This lab starts its own disposable instance with enforcement enabled on loopback. It leaves an existing emulator on 4566 alone. No persistent volume is mounted. Record the image digest if you want identical runs later.

**Easy mode** • From the updated repository root, inspect and run the script.

```bash
cat 07-AWS/floci-iam-lab.sh
bash 07-AWS/floci-iam-lab.sh
```

**Manual mode** • Start a fresh Bash child shell with `bash`. Paste steps 1 to 6 in order into that shell. The commands set strict error handling and change credential variables only there. Run `exit` after step 6. Avoid sourcing this script in your normal shell. Run one mode at a time.

### Step 1 · Start an isolated IAM practice server

```bash
set -euo pipefail
set +x
for tool in docker aws curl python3 cmp grep; do
  command -v "$tool" >/dev/null || { echo "Missing $tool"; exit 1; }
done
docker version >/dev/null
aws --version
work=$(mktemp -d)
cid=""
cleanup() {
  if [[ -n "$cid" ]]; then docker stop "$cid" >/dev/null || echo "Check container $cid"; fi
  rm -f "$work"/{trust.json,read.json,source,result,error}
  rmdir "$work"
}
trap cleanup EXIT
cid=$(docker run -d --rm -p 127.0.0.1:14566:4566 \
  -e FLOCI_SERVICES_IAM_ENFORCEMENT_ENABLED=true floci/floci:latest)
echo "Temporary container $cid"
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
endpoint=http://127.0.0.1:14566
for i in {1..30}; do
  if curl -fs --max-time 2 "$endpoint/_floci/health" >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 3 "$endpoint/_floci/health"
echo
docker logs "$cid" 2>&1 | grep -i 'policy enforcement enabled' ||
  { echo "Cannot confirm enforcement. Check Floci version and startup logs."; exit 1; }
```

The left port is on your VM. The right port is inside Docker. The cleanup trap records the exact container ID. On exit it stops only this temporary instance. If startup fails, check Docker permissions, port availability and the image version. The startup banner check intentionally stops on unrecognized versions.

### Step 2 · Verify the caller and create two test files

```bash
unset AWS_SESSION_TOKEN AWS_SECURITY_TOKEN AWS_PROFILE AWS_DEFAULT_PROFILE
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_DEFAULT_OUTPUT=json AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
floci() {
  aws --region us-east-1 --endpoint-url "$endpoint" "$@"
}
floci sts get-caller-identity
bucket=iam-study-$(python3 -c 'import uuid; print(uuid.uuid4().hex)')
printf 'issue=101 status=open\n' > "$work/source"
floci s3api create-bucket --bucket "$bucket"
for key in reports/101.txt private/101.txt; do
  floci s3api put-object --bucket "$bucket" --key "$key" --body "$work/source"
done
floci s3api list-objects-v2 --bucket "$bucket" --query 'Contents[].Key'
```

The wrapper always specifies the local endpoint. The dummy credentials are for emulator setup. Two existing object paths in the emulator prevent a missing object from being confused with an authorization failure. Expect both paths in the setup listing.

### Step 3 · Create a user, group and role

```bash
user_arn=$(floci iam create-user --user-name ReaderLab --query User.Arn --output text)
floci iam create-group --group-name Analysts
floci iam add-user-to-group --user-name ReaderLab --group-name Analysts
floci iam get-group --group-name Analysts --query 'Users[].UserName'
cat > "$work/trust.json" <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"AWS": "$user_arn"},
    "Action": "sts:AssumeRole"
  }]
}
JSON
role_arn=$(floci iam create-role --role-name ReportReader \
  --assume-role-policy-document "file://$work/trust.json" --query Role.Arn --output text)
floci iam put-group-policy --group-name Analysts --policy-name AssumeReader \
  --policy-document "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Resource\":\"$role_arn\"}]}"
```

Look for ReaderLab in the group. The group can request the role. It has no direct S3 grant. The trust document names the generated user ARN instead of guessing the account ID. An IAM group cannot be the Principal of this trust policy.

### Step 4 · Grant only report reads and deny uploads

```bash
cat > "$work/read.json" <<JSON
{
  "Version": "2012-10-17",
  "Statement": [
    {"Sid":"ReadReports","Effect":"Allow","Action":"s3:GetObject",
     "Resource":"arn:aws:s3:::$bucket/reports/*"},
    {"Sid":"BlockUploads","Effect":"Deny","Action":"s3:PutObject",
     "Resource":"arn:aws:s3:::$bucket/*"}
  ]
}
JSON
floci iam put-role-policy --role-name ReportReader --policy-name ReadReports \
  --policy-document "file://$work/read.json"
floci iam get-role-policy --role-name ReportReader --policy-name ReadReports
```

The inline policy belongs to this one role. A customer-managed policy can be reused and versioned separately. The private prefix has no read grant. Uploads have an explicit deny that would still apply if another policy granted uploads. The failed upload alone cannot distinguish explicit from implicit denial. Read the policy to explain why.

### Step 5 · Switch identity and test four permissions

```bash
keys=$(floci iam create-access-key --user-name ReaderLab \
  --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)
(
  read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY <<< "$keys"
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
  floci sts get-caller-identity --query Arn
  session=$(floci sts assume-role --role-arn "$role_arn" --role-session-name practice \
    --duration-seconds 900 --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)
  read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<< "$session"
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
  caller=$(floci sts get-caller-identity --query Arn --output text)
  echo "$caller"
  [[ "$caller" == */assumed-role/ReportReader/practice || "$caller" == *:assumed-role/ReportReader/practice ]] ||
    { echo "Wrong role session"; exit 1; }
  # Check the role permissions
  floci s3api get-object --bucket "$bucket" --key reports/101.txt "$work/result"
  cmp "$work/source" "$work/result"
  echo "PASS: report content matches"
  expect_denied() {
    if floci "$@" > /dev/null 2>"$work/error"; then
      echo "FAIL: unexpected success for $2"; exit 1
    fi
    grep -Eq '\(AccessDenied(Exception)?\)' "$work/error" ||
      { cat "$work/error"; echo "Unexpected error"; exit 1; }
    echo "PASS: denied $2"
  }
  expect_denied s3api get-object --bucket "$bucket" --key private/101.txt "$work/result"
  expect_denied s3api put-object --bucket "$bucket" --key reports/new.txt --body "$work/source"
  expect_denied s3api list-objects-v2 --bucket "$bucket"
)
```

The parentheses isolate credential changes. The first identity should be the user and the second should end with `assumed-role/ReportReader/practice`. Temporary credentials require all three values. Never echo the key material or run this with shell tracing.

| Operation | Expected result | Why |
|---|---|---|
| Read reports/101.txt | PASS and identical bytes | Object matches ReadReports |
| Read private/101.txt | AccessDenied | No matching read allow |
| Write reports/new.txt | AccessDenied | BlockUploads explicitly denies writing |
| List objects | AccessDenied | No bucket-level list permission |

An unexpected success fails the test. Network failures, unrecognized error codes and missing objects also stop the script. Investigate them separately. Emulation does not certify a production AWS policy.

### Step 6 · Verify and clean up

```bash
unset keys
floci s3api list-objects-v2 --bucket "$bucket" --query 'Contents[].Key'
echo "Finished. The EXIT trap stops the disposable emulator."
```

Manual mode only, type `exit` now. Expect only the original two keys before cleanup. Run `docker ps --filter publish=14566` afterward. If interrupted by a machine crash, check the printed container ID before stopping anything.

**Extra exercise.** In a local copy change the allow resource to end in `/reports/102.txt`. Predict which check fails first. Restore it and rerun. Then explain why adding ListBucket would expand the requirements.

## 4. Production design

```mermaid
flowchart TD
    H[Engineer with MFA] --> I[Identity Center]
    I --> O[Operations role]
    G[GitHub Actions OIDC] --> D[Deployment role]
    D -->|Deploy approved revision| E[ECS service]
    E --> X[Execution role]
    X --> R[ECR and startup logs]
    E --> T[Application task role]
    T --> S[Read reports in S3]
    O --> L[Inspect CloudWatch logs]
```

Separate deployment, startup and runtime access. A CI job may update a service without reading customer records. Restrict OIDC trust to the approved audience and subject, including the intended repository and branch or environment. Protect that environment with review rules. Scope iam:PassRole to approved roles and the intended service. An ECS execution role supports platform operations such as pulling images. Application code uses the task role. On EC2 attach a role through an instance profile. For EKS use workload identities such as EKS Pod Identity or IRSA.

## Production troubleshooting

**Read-only investigation** • Use an approved AWS profile and account. These are real AWS commands, separate from the Floci lab. Replace sample names. Run identity checks in the failing runtime when authorized. An operator profile identifies the operator only. Do not share credentials, full policies or unredacted logs publicly.

```bash
# Inside the affected workload if it already has the CLI
aws sts get-caller-identity
# In your separate operator shell
profile=ops-readonly
role=ReportReader
aws --profile "$profile" sts get-caller-identity
aws --profile "$profile" iam get-role --role-name "$role" \
  --query 'Role.{Trust:AssumeRolePolicyDocument,Boundary:PermissionsBoundary}'
aws --profile "$profile" iam list-attached-role-policies --role-name "$role"
aws --profile "$profile" iam list-role-policies --role-name "$role"
# Use an actual inline policy name returned above
aws --profile "$profile" iam get-role-policy --role-name "$role" --policy-name ReadReports
```

For an attached managed policy inspect the current default version. Set POLICY_ARN to a returned ARN first.

```bash
version=$(aws --profile "$profile" iam get-policy --policy-arn "$POLICY_ARN" \
  --query Policy.DefaultVersionId --output text)
aws --profile "$profile" iam get-policy-version --policy-arn "$POLICY_ARN" \
  --version-id "$version" --query PolicyVersion.Document
```

### Incident A · Reports return 403 after deployment

1. Record UTC time, request ID, account, caller ARN, action, Region and sanitized key. Check whether every prefix or only one is affected.
2. Compare the actual task role with the last working revision. Identify whether the app first calls ListObjectsV2, HeadObject or GetObject. A missing key may return 403 if listing is forbidden.
3. Compare the exact object ARN including case and prefix. Review bucket and endpoint policies, explicit denies, SCPs, session policy and boundary. For SSE-KMS check kms:Decrypt and key authorization.
4. If the new app lists a whole bucket unnecessarily, use the known key. If listing is required, scope ListBucket to the bucket and restrict the requested prefix with a condition.
5. Roll back the faulty deployment or review a minimal permission change through infrastructure code. Verify a permitted synthetic read and a forbidden read in an approved test environment. Record evidence and add a regression test.

### Incident B · Pipeline cannot assume a role

Check the failing STS operation first. For AssumeRole compare the source principal, target role, trust and required external ID or MFA. For AssumeRoleWithWebIdentity check issuer, audience, exact subject and workflow permission to request an ID token. An environment-based subject differs from a branch-based subject. Inspect metadata without printing the token. Repeat with the approved workflow and confirm the session ARN.

### Incident C · Deployment works but tasks cannot start

Check the ECS stopped reason. An image authorization error points toward execution-role ECR permissions or registry policy. A timeout points toward DNS, routes, NAT or endpoints. If the application already started and fails an SDK call, inspect the task role. Verify the replacement task becomes healthy and serves a synthetic request.

### Incident D · ExpiredToken or invalid credentials

Check the active credential source, session expiry, system clock and whether all three temporary values were supplied. Refresh the approved SSO session or repair workload credential refresh. Stale environment credentials can override the intended provider. Avoid replacing temporary credentials with hardcoded keys.

### Incident E · An AWS key was committed to Git

Treat the key as exposed. Notify the incident owner, contain or deactivate it under the response procedure, replace affected dependencies with temporary access and examine activity from the earliest possible exposure. Investigate sessions already issued and any unexpected changes. Preserve evidence securely. Coordinate Git history cleanup and enable secret scanning. A Git reset alone leaves the credential usable.

### Incident F · Policy changed but access still fails

Check account, policy attachment, managed policy default version and exact request conditions. Allow for propagation using bounded retries. Check whether the change affects new sessions only, such as a trust change. Avoid repeatedly broadening permissions. Reproduce with a fresh authorized session and compare against a known good request.

**Audit example** • Search management events in the appropriate Region and time window. For STS endpoint routing, check the Region where AWS recorded the event.

```bash
aws --profile "$profile" cloudtrail lookup-events --region ap-south-1 \
  --lookup-attributes AttributeKey=EventName,AttributeValue=AssumeRole \
  --max-items 10 --query 'Events[].[EventTime,EventName,Username,EventId]'
```

CloudTrail Event history covers management events. S3 object reads require appropriate data-event logging configured beforehand. Missing history alone does not establish that no request occurred.

## Interview 1

**Speak for one minute** • STS succeeded but GetObject failed. Which decision succeeded and which failed?

<details>
<summary>Check your reasoning</summary>

Separate role trust from resource authorization. Check the actual role, object prefix and applicable policies.

</details>

### Day 1 questions and answers

<details>
<summary>1. What is IAM?</summary>

It controls identities and access to AWS resources. I describe a request as a principal performing an action on a resource under specific conditions.

</details>
<details>
<summary>2. Authentication versus authorization?</summary>

Authentication identifies the caller. Authorization checks what the caller may do. A successful STS identity lookup can coexist with an S3 denial.

</details>
<details>
<summary>3. What is the account root user?</summary>

It is the special identity associated with the account. Protect it with MFA, avoid access keys and reserve its use for tasks that require root.

</details>
<details>
<summary>4. User versus role?</summary>

A user is a persistent identity that can have long-lived credentials. A role is assumed to obtain a temporary session. I use roles for applications.

</details>
<details>
<summary>5. Can an IAM group assume a role?</summary>

A group distributes policies to users. A member calls STS as a principal. The group itself cannot assume roles or contain roles.

</details>
<details>
<summary>6. What does STS return?</summary>

Temporary access key ID, secret access key, session token and expiration. An SDK using a supported credential provider can refresh them automatically.

</details>
<details>
<summary>7. What is least privilege?</summary>

Grant only the actions, resources and conditions required. In this lab I grant GetObject under reports and test that listing and writing fail.

</details>
<details>
<summary>8. Trust policy versus permissions policy?</summary>

Trust determines who can obtain the role. Permissions determine what its session may do. I troubleshoot these as separate requests.

</details>
<details>
<summary>9. Implicit versus explicit deny?</summary>

Implicit denial results from missing permission. An applicable explicit Deny overrides a matching Allow. Adding another Allow cannot override that Deny.

</details>
<details>
<summary>10. Managed versus inline policy?</summary>

Managed policies are independent and reusable. Inline policies belong to one identity. Customer-managed policies give the team version control over the policy document in IAM.

</details>
<details>
<summary>11. What is a permissions boundary?</summary>

It sets a maximum for identity-based permissions. A team may create roles limited by a boundary, but the roles still need permission grants.

</details>
<details>
<summary>12. What is an SCP?</summary>

An Organizations guardrail limiting affected principals in member accounts. An administrator policy in a member account cannot override an applicable SCP denial.

</details>
<details>
<summary>13. How does cross-account access work?</summary>

Grant the caller permission to assume the target role and trust the caller in that role. After STS succeeds, evaluate the target session's resource access separately.

</details>
<details>
<summary>14. What is iam:PassRole?</summary>

It permits assigning a role to an AWS service during an operation such as creating a function. Restrict the role ARN and service to avoid delegating excessive power.

</details>
<details>
<summary>15. Why can I download an object but not list its bucket?</summary>

GetObject targets object ARNs. ListBucket targets a bucket ARN. The application might only need the first.

</details>
<details>
<summary>16. How should EC2 read S3?</summary>

Attach a scoped role through an instance profile. Use the SDK credential provider chain and verify the workload ARN. Keep permanent keys out of the image.

</details>
<details>
<summary>17. How do you connect GitHub Actions to AWS?</summary>

Configure OIDC federation with tightly scoped trust and a short-lived deployment role. Restrict repository and branch or environment, then verify the caller before deployment.

</details>
<details>
<summary>18. Which ECS role handles a failed image pull?</summary>

Start with the execution role for a Fargate task. Review ECR access and connectivity. The task role is for the running application's API requests.

</details>
<details>
<summary>19. What do you do after an access key leak?</summary>

Contain the credential immediately under the incident procedure, investigate usage and sessions, restore service safely, then remove exposed copies and prevent recurrence.

</details>
<details>
<summary>20. How do you prove an IAM change is safe?</summary>

Review the policy diff and validate it with IAM Access Analyzer. Test a required action and a prohibited action using the intended principal in a sandbox. Monitor the rollout and keep the previous policy available for rollback.

</details>

## References and further practice

- [Floci IAM and enforcement](https://floci.io/floci/services/iam/) and [STS](https://floci.io/floci/services/sts/)
- [AWS IAM security practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)
- [Policy evaluation rules](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic_policy-eval-denyallow.html)
- [Troubleshoot AccessDenied](https://docs.aws.amazon.com/IAM/latest/UserGuide/troubleshoot_access-denied.html)
- [ECS IAM roles](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs-iam-role-overview.html)
- [GitHub Actions OIDC for AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)
- [CloudTrail event history](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/view-cloudtrail-events.html)

**Next exercise** • Draw how a private EC2 instance reaches S3 through a gateway endpoint. Mark the role policy, endpoint policy, route table and bucket policy. Which problem would produce a timeout and which would produce a signed 403?

**Finish Day 1** • Record the two caller identities in redacted form and explain the three denied requests. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 2](#day-2)

---

## Day 2

### VPC networking

**Goal** • Draw six subnets and trace traffic through the correct route table.

**Keep as evidence** • Capture the missing default route and the four successful checks after recovery.

[Original lesson](AWS-VPC.md) · [Interview questions](#interview-2) · [Course map](#course-map)

**Scenario** • Users can reach an HTTPS API, but half the servers cannot download updates. Build the network, reproduce a missing route and prove which subnet configuration changed.

## 1. What a VPC does

A Virtual Private Cloud is a logically isolated network in an AWS Region. You select address ranges, divide them into subnets, choose paths and control access. Linux has its own routing table inside the VM. A VPC route table makes another routing decision outside that VM. Correct output from `ip route` alone cannot prove the VPC path works.

| Building block | Job | Common mistake |
|---|---|---|
| CIDR | Specifies a range by prefix length | Choosing a range already used by an office VPN |
| Availability Zone | Failure domain within a Region | Putting both application replicas in one zone |
| Subnet | One AZ and a range for interfaces | Assuming its name determines reachability |
| ENI | Network interface with addresses and security groups | Checking a different interface from the one used by the service |
| Internet gateway (IGW) | Internet path for appropriately addressed resources | Attaching it without adding a route |
| Public NAT gateway | Lets private IPv4 clients initiate outbound sessions | Expecting inbound SSH through NAT |
| Elastic IP | Allocated public IPv4 address | Forgetting costs when the lab ends |
| Route table | Maps destination prefixes to targets | Editing the main table while a subnet uses a custom table |
| Security group (SG) | Stateful allow rules on supported resources | Opening an app port to the world instead of the ALB group |
| Network ACL | Ordered stateless subnet rules | Omitting response ports |
| VPC endpoint | Private service access | Assuming endpoint connectivity grants IAM permissions |

## 2. Plan the addresses

The example matches [the Terraform subnet calculation](network/main.tf). A /16 contains 65,536 IPv4 addresses. A /24 contains 256. AWS normally reserves the first four and last address of each IPv4 subnet. In 10.20.11.0/24 these are .0, .1, .2, .3 and .255. The normal assignable range is .4 through .254, giving 251. Allow capacity for load balancers, workload interfaces, endpoints and deployment surges.

| Subnet | AZ A | AZ B | IPv4 default |
|---|---|---|---|
| Public | 10.20.1.0/24 | 10.20.2.0/24 | IGW |
| Application | 10.20.11.0/24 | 10.20.12.0/24 | Matching zonal NAT |
| Database | 10.20.21.0/24 | 10.20.22.0/24 | None |

```bash
python3 - <<'PY'
from ipaddress import ip_network
from itertools import combinations
vpc = ip_network("10.20.0.0/16")
nets = [ip_network(f"10.20.{n}.0/24") for n in (1,2,11,12,21,22)]
assert all(n.subnet_of(vpc) for n in nets)
assert not any(a.overlaps(b) for a,b in combinations(nets,2))
for n in nets:
    print(n, n.num_addresses - 5, "normally assignable")
PY
```

### Incoming application traffic

```mermaid
flowchart TD
  U[Client] -->|HTTPS 443| L[Internet-facing ALB]
  subgraph A[Zone A]
    X[Private API A] -->|5432| D[Database writer]
  end
  subgraph B[Zone B]
    Y[Private API B] -->|5432| D
    S[Standby]
  end
  L -->|8000| X
  L -->|8000| Y
  D -. replication .-> S
```

An internet-facing ALB spans public subnets. It forwards requests using private connectivity. Both API replicas use the database endpoint. The writer location can change on failover. A public NAT gateway is not in this inbound path.

### Outgoing application traffic

```mermaid
flowchart TD
  A[App A] --> RA[App A route table] --> NA[Public NAT A]
  B[App B] --> RB[App B route table] --> NB[Public NAT B]
  NA --> G[Internet gateway]
  NB --> G
  G --> P[External package repository]
  RA -. optional S3 prefix .-> E[S3 gateway endpoint]
  RB -. optional S3 prefix .-> E
```

The app sends to an external IPv4 destination. Its matching default points to NAT. NAT translates the source and uses the public subnet's IGW route. Return traffic follows the translation state. A more specific S3 prefix list can route matching traffic to a gateway endpoint instead. The pictured S3 endpoint is an optional design extension.

### Read a route table like a Linux administrator

| Destination | App A target | Meaning |
|---|---|---|
| 10.20.0.0/16 | local | VPC-internal traffic, subject to controls |
| S3 managed prefix list, optional | gateway endpoint | Matching regional S3 destinations |
| 0.0.0.0/0 | NAT A | Other IPv4 destinations |

Longest matching prefix wins. A request to 10.20.21.15 follows the local route over the default. A subnet has one effective table. Without explicit association it uses the main table. IPv6 has separate routes. For outbound-only internet access from a private IPv6 subnet, consider an egress-only internet gateway and an appropriate ::/0 route.

## 3. Security and DNS

| Property | Security group | Network ACL |
|---|---|---|
| Scope | Resource network interface | Subnet boundary |
| Evaluation | Combined allow rules | First matching rule, lowest number first |
| Action | Allow | Allow or deny |
| Return traffic | Automatically allowed for tracked sessions | Explicit matching rules required |
| Typical starting point | New custom group has no inbound rules | Default ACL permits traffic, new custom ACL initially denies |

For a client using TCP source port 49160 to reach API port 8000, the reply goes to 49160. Check both directions at both subnet boundaries. Choose ephemeral ranges for the actual operating system and intermediaries. SG references identify permitted sources and do not create routes.

Enable VPC DNS support and DNS hostnames where required for private hosted zones and interface endpoint private DNS. Gateway endpoints for S3 and DynamoDB use route tables. Interface endpoints use private ENIs, security groups and usually DNS. Review endpoint policy and IAM separately.

## 4. Floci lab

**Prerequisites** • Bash, local Docker, AWS CLI v2, curl, Python 3, free loopback port 14567 and permission to pull the Floci image. Use a dedicated lab VM. No live AWS profile is required. Never remove the endpoint override to run these creation commands against real AWS.

**Automatic mode** • From the updated repository root run these commands.

```bash
cat 07-AWS/floci-vpc-lab.sh
bash 07-AWS/floci-vpc-lab.sh
```

**Manual mode** • Type `bash` to enter a fresh child shell first. Paste the following seven blocks in order. Strict error handling can terminate that child shell on failure. Do not source this in your normal session. Run one mode at a time.

### Step 1 · Launch a private emulator

Run this in a new Bash child shell. The local port differs from your existing 4566 and IAM lab 14566. The container ID limits cleanup to this instance. ec is a shortcut for the local EC2 API. value uses --query to capture an ID so you do not have to copy it. No Docker socket or persistent volume is mounted.

```bash
#!/usr/bin/env bash
set -euo pipefail
for tool in docker aws curl python3; do
  command -v "$tool" >/dev/null || { echo "Missing $tool"; exit 1; }
done
docker version >/dev/null
aws --version
cid=$(docker run --rm -d -p 127.0.0.1:14567:4566 floci/floci:latest)
echo "Temporary Floci container $cid"
trap 'docker stop "$cid" >/dev/null || echo "Inspect container $cid"' EXIT
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
unset AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SESSION_TOKEN AWS_SECURITY_TOKEN
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
endpoint=http://127.0.0.1:14567
for i in {1..30}; do
  if curl -fs --max-time 2 "$endpoint/_floci/health" >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 3 "$endpoint/_floci/health"
echo
ec() {
  aws --region us-east-1 --endpoint-url http://127.0.0.1:14567 ec2 "$@"
}
value() {
  local query=$1 result
  shift
  result=$(ec "$@" --query "$query" --output text) || return 1
  [[ -n "$result" && "$result" != None ]] || { echo "Missing $query" >&2; return 1; }
  printf '%s\n' "$result"
}
```

### Step 2 · Create the VPC and six subnets

The subnet helper takes the AZ suffix and the third octet. Expect six distinct rows. The subnet names are shell variables, not AWS tags. An ID names a resource, while the CIDR describes its address range.

```bash
vpc=$(value Vpc.VpcId create-vpc --cidr-block 10.20.0.0/16)
echo "VPC $vpc"
subnet() {
  value Subnet.SubnetId create-subnet --vpc-id "$vpc" \
    --availability-zone "us-east-1$1" --cidr-block "10.20.$2.0/24"
}
pub_a=$(subnet a 1)
pub_b=$(subnet b 2)
app_a=$(subnet a 11)
app_b=$(subnet b 12)
db_a=$(subnet a 21)
db_b=$(subnet b 22)
ec describe-subnets --filters "Name=vpc-id,Values=$vpc" \
  --query 'Subnets[].[SubnetId,AvailabilityZone,CidrBlock]' --output table
```

### Step 3 · Attach the IGW and associate public and database tables

Attaching a gateway gives the VPC a target. Creating a route selects that target. Associating the table determines which subnets use it. Database subnets have no internet default. The VPC main table still exists.

```bash
igw=$(value InternetGateway.InternetGatewayId create-internet-gateway)
ec attach-internet-gateway --internet-gateway-id "$igw" --vpc-id "$vpc"
table_id() { value RouteTable.RouteTableId create-route-table --vpc-id "$vpc"; }
associate() {
  ec associate-route-table --route-table-id "$1" --subnet-id "$2" >/dev/null
}
public_rt=$(table_id)
ec create-route --route-table-id "$public_rt" --destination-cidr-block 0.0.0.0/0 --gateway-id "$igw"
associate "$public_rt" "$pub_a"
associate "$public_rt" "$pub_b"
db_rt=$(table_id)
associate "$db_rt" "$db_a"
associate "$db_rt" "$db_b"
```

### Step 4 · Build independent application egress paths

A public zonal NAT uses an Elastic IP and a public subnet. Wait for availability before pointing the matching private table to it. In real AWS this design incurs charges. This lab only uses local records.

```bash
new_nat() {
  local allocation nat state
  allocation=$(value AllocationId allocate-address --domain vpc) || return 1
  nat=$(value NatGateway.NatGatewayId create-nat-gateway --subnet-id "$1" \
    --allocation-id "$allocation") || return 1
  for i in {1..30}; do
    state=$(value 'NatGateways[0].State' describe-nat-gateways --nat-gateway-ids "$nat") || return 1
    if [[ "$state" == available ]]; then echo "$nat"; return 0; fi
    if [[ "$state" == failed ]]; then break; fi
    sleep 1
  done
  echo "NAT $nat state $state" >&2
  return 1
}
nat_a=$(new_nat "$pub_a")
nat_b=$(new_nat "$pub_b")
rt_a=$(table_id)
rt_b=$(table_id)
associate "$rt_a" "$app_a"
associate "$rt_b" "$app_b"
add_default() {
  ec create-route --route-table-id "$1" --destination-cidr-block 0.0.0.0/0 --nat-gateway-id "$2"
}
add_default "$rt_a" "$nat_a"
add_default "$rt_b" "$nat_b"
```

### Step 5 · Define ingress for three tiers

192.0.2.0/24 is a documentation range. No real office is being allowed. Read the returned ingress rules. These groups are definitions only. There are no attached ALBs, instances or databases. Outbound defaults have not been hardened.

```bash
group_id() {
  value GroupId create-security-group --vpc-id "$vpc" --group-name "$1" --description "$1"
}
web=$(group_id lab-alb)
api=$(group_id lab-api)
db=$(group_id lab-db)
ec authorize-security-group-ingress --group-id "$web" --protocol tcp --port 443 --cidr 192.0.2.0/24
ec authorize-security-group-ingress --group-id "$api" --protocol tcp --port 8000 --source-group "$web"
ec authorize-security-group-ingress --group-id "$db" --protocol tcp --port 5432 --source-group "$api"
ec describe-security-groups --group-ids "$web" "$api" "$db" \
  --query 'SecurityGroups[].[GroupName,IpPermissions]' --output json
```

### Step 6 · Validate associations and default routes

The Python check reads EC2 JSON. It compares the actual associations and IPv4 default targets to the design. It rejects a blackhole default. Four PASS lines mean the configuration matches those checks. This does not test packets, DNS, local routes, ACLs or SG enforcement.

```bash
check_routes() {
  ec describe-route-tables --route-table-ids "$public_rt" "$rt_a" "$rt_b" "$db_rt" --output json |
  python3 -c '
import json, sys
rows = {r["RouteTableId"]: r for r in json.load(sys.stdin)["RouteTables"]}
for spec in sys.argv[1:]:
    table, target, *subnets = spec.split(",")
    row = rows[table]
    attached = {a.get("SubnetId") for a in row["Associations"]}
    if set(subnets) != attached:
        sys.exit("Wrong subnet association for " + table)
    defaults = [r for r in row["Routes"] if r.get("DestinationCidrBlock") == "0.0.0.0/0"]
    actual = [r.get("NatGatewayId") or r.get("GatewayId") for r in defaults]
    if actual != ([] if target == "none" else [target]) or any(r.get("State") == "blackhole" for r in defaults):
        sys.exit(f"Route mismatch {table}: expected {target}, found {actual}")
    print("PASS", table, target)
' "$public_rt,$igw,$pub_a,$pub_b" "$rt_a,$nat_a,$app_a" "$rt_b,$nat_b,$app_b" "$db_rt,none,$db_a,$db_b"
}
check_routes
```

### Step 7 · Break and restore the app B route

Only the emulator loses a route. Read the Route mismatch message and the table before the repair. The script expects the specific missing route, rejects unrelated errors and restores the original NAT target. Expect four final PASS lines and a recovery message.

```bash
# Remove only app B's default route in this disposable emulator.
ec delete-route --route-table-id "$rt_b" --destination-cidr-block 0.0.0.0/0
if report=$(check_routes 2>&1); then
  echo "Unexpected success after route deletion"; exit 1
elif [[ "$report" != *"Route mismatch $rt_b: expected $nat_b, found []"* ]]; then
  echo "$report"; exit 1
fi
echo "$report"
ec describe-route-tables --route-table-ids "$rt_b" --query 'RouteTables[0].Routes' --output table
add_default "$rt_b" "$nat_b"
check_routes
echo "PASS: app B route restored. No traffic was sent through the VPC."
```

**Cleanup** • In manual mode type `exit`. The EXIT trap stops the container created by this run and Docker removes it. In automatic mode cleanup happens on script exit. Check `docker ps --filter publish=14567`. If the VM was interrupted, inspect the printed container ID before stopping anything. The image can remain cached.

**Local troubleshooting** • An occupied port means you should inspect its owner before starting another instance. A missing command means install the listed dependency. For an unsupported operation capture the image digest and API error. If needed review the pinned version of your own environment. This exercise uses the current latest image and its behavior can change. The real Docker and AWS CLI run has not been verified in the authoring environment.

## 5. Production troubleshooting

Start with the exact source, destination, protocol, port, timestamp, affected AZs and last known good release. Compare a working path with the failed path before changing access rules.

```mermaid
flowchart TD
  A[Client error] --> B{DNS resolves correctly?}
  B -->|No| C[Resolver and zone checks]
  B -->|Yes| D{TCP connects?}
  D -->|No| E[Routes, filters and listener]
  D -->|Yes| F{TLS succeeds?}
  F -->|No| G[Hostname, chain and expiry]
  F -->|Yes| H[HTTP status and application logs]
```

**Linux checks** • Use only an authorized service hostname. The example is a placeholder. Test from the affected environment.

```bash
host=api.example.com
getent ahostsv4 "$host"
dig +short "$host" A
ip route
ss -lnt
curl -sS --connect-timeout 3 --max-time 8 -o /dev/null \
  -w 'HTTP %{http_code} DNS %{time_namelookup} TCP %{time_connect} TLS %{time_appconnect} Total %{time_total}\n' \
  "https://$host/health"
```

Curl timings above are cumulative milestones. Run ss on the server to check the actual listening address. A process listening only on loopback cannot accept ALB traffic on its private IP.

**Optional real AWS inspection** • These commands are separate from Floci. Use an approved read-only profile. Replace the example Region, VPC and subnet. Keep infrastructure output private.

```bash
inspect_aws() { aws --profile ops-readonly --region ap-south-1 --no-cli-pager "$@"; }
inspect_aws sts get-caller-identity
vpc_id=vpc-REPLACE
subnet_id=subnet-REPLACE
inspect_aws ec2 describe-subnets --subnet-ids "$subnet_id" --query 'Subnets[].[VpcId,AvailabilityZone,CidrBlock,AvailableIpAddressCount]'
inspect_aws ec2 describe-route-tables --filters "Name=association.subnet-id,Values=$subnet_id"
# If no explicit association, inspect the VPC main table
inspect_aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$vpc_id" Name=association.main,Values=true
inspect_aws ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$vpc_id" --query 'NatGateways[].[NatGatewayId,SubnetId,State]'
inspect_aws ec2 describe-network-acls --filters "Name=association.subnet-id,Values=$subnet_id"
inspect_aws ec2 describe-network-interfaces --filters "Name=subnet-id,Values=$subnet_id" --query 'NetworkInterfaces[].[NetworkInterfaceId,PrivateIpAddress,Groups]'
inspect_aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$vpc_id"
```

| Symptom | Evidence and response | Recovery test |
|---|---|---|
| Only app B cannot download patches | Compare effective A and B routes. Check NAT B state and its public subnet IGW route. Restore the reviewed route in infrastructure code. | Test the same repository from both AZs. |
| Public instance times out | Verify public IPv4, IGW attachment, route, intended SG source, ACL return ports and OS firewall. Prefer managed access over public SSH. | Recheck only the approved management path. |
| ALB reports unhealthy targets | Inspect target reason, port, bind address, health URL, status matcher and API SG source. | Confirm target recovery and read a synthetic record. |
| API cannot reach RDS | Resolve the endpoint, check TCP 5432, app SG egress, DB SG ingress and ACLs. Distinguish timeout from authentication failure. | Run an approved read-only test query. |
| Office DNS fails but VPC DNS works | Inspect conditional forwarding, inbound Resolver endpoint IPs, VPN return routes and TCP plus UDP 53. | Resolve from the office and compare answer and TTL. |
| S3 returns 403 | Confirm the response is from S3. Review object key, caller, bucket, endpoint and KMS policies. Opening all ports cannot fix an authorization failure. | Verify permitted and forbidden requests in a sandbox. |
| Pods remain pending during scaling | Compare free subnet addresses, CNI events, ENI limits and node capacity. Plan spare IPs for rollouts. | Schedule a controlled test workload and check available addresses. |
| Intermittent outbound timeouts | Compare destination patterns, NAT ErrorPortAllocation and packet drops, connection reuse and downstream limits. | Check successful requests and latency under representative load. |

Use VPC Flow Logs for available network metadata, including ACCEPT and REJECT. They do not contain packet payloads or identify every responsible rule. Reachability Analyzer examines supported configuration paths without sending a live application request. Confirm the final recovery with a real authorized request.

## Interview 2

**Speak for one minute** • Why did only zone B lose internet access?

<details>
<summary>Check your reasoning</summary>

Compare the two route associations and NAT targets. Explain why the local route still works.

</details>

### Day 2 questions and answers

<details>
<summary>1. What is a VPC?</summary>

A regional logical network with address ranges, routing and security controls. It can contain subnets in multiple AZs.

</details>
<details>
<summary>2. Can a subnet span AZs?</summary>

No. Use a separate subnet in each AZ for resilient placement.

</details>
<details>
<summary>3. How many usable IPv4 addresses are in a normal AWS /24?</summary>

256 total minus five reserved gives 251. Leave room for ENIs and scaling.

</details>
<details>
<summary>4. What makes a subnet public?</summary>

A direct route to an IGW. An instance also needs public addressing and permitted traffic for direct IPv4 internet communication.

</details>
<details>
<summary>5. What is an isolated subnet?</summary>

In this design it has no internet default. Local and explicitly routed private dependencies can still work.

</details>
<details>
<summary>6. IGW versus public NAT gateway?</summary>

An IGW connects the VPC to the internet. Public NAT translates outbound sessions for private clients through an IGW.

</details>
<details>
<summary>7. Why two NAT gateways here?</summary>

Each zonal NAT supports its own zone. It reduces a cross-zone dependency at additional cost. Endpoints may reduce NAT traffic.

</details>
<details>
<summary>8. What if no route table is explicitly associated?</summary>

The subnet inherits the VPC main route table. Check it before concluding routing is missing.

</details>
<details>
<summary>9. Which route wins between /16 and /0?</summary>

The /16 for matching addresses because it is more specific. Other destinations may use /0.

</details>
<details>
<summary>10. What is a blackhole route?</summary>

A route with an unavailable target. Confirm target lifecycle and replace or restore it through change control.

</details>
<details>
<summary>11. How are SGs and ACLs different?</summary>

SGs are stateful allow lists. ACLs evaluate ordered allow and deny rules without tracking connections.

</details>
<details>
<summary>12. Can an SG block one IP with an explicit deny?</summary>

No. Narrow the allow list or use an appropriate filtering layer such as an ACL or WAF for supported web traffic.

</details>
<details>
<summary>13. Why can TCP fail when the inbound port is allowed?</summary>

Return traffic can be blocked by a stateless ACL or a missing return route. Check the complete path and listener.

</details>
<details>
<summary>14. How can a private instance reach S3 without NAT?</summary>

Use a regional S3 gateway endpoint associated with its route table and permit the required actions through applicable policies.

</details>
<details>
<summary>15. Gateway versus interface endpoint?</summary>

Gateway endpoints use prefix-list routes. Interface endpoints use private ENIs and SGs. Verify service support, DNS and pricing.

</details>
<details>
<summary>16. Is VPC peering transitive?</summary>

No. A-to-B and B-to-C peering do not create A-to-C reachability. Use a deliberate topology such as Transit Gateway.

</details>
<details>
<summary>17. Why avoid overlapping CIDRs?</summary>

Overlap makes route selection ambiguous across connected networks and prevents standard VPC peering. Coordinate IP allocation early.

</details>
<details>
<summary>18. Why can a VPN be up yet applications time out?</summary>

Tunnel state does not prove prefix advertisement, return routing, MTU compatibility or filter rules.

</details>
<details>
<summary>19. How would you diagnose a single-AZ outage?</summary>

Compare working and failing subnets, route associations, NAT state, IP capacity and target health. Restore the smallest confirmed configuration difference.

</details>
<details>
<summary>20. How do you prove a VPC fix worked?</summary>

Repeat the failing request from the original source, check both zones, verify permitted and prohibited paths, monitor error rate and record the change.

</details>

## Further reading

[Floci EC2 operations](https://floci.io/floci/services/ec2/) · [AWS two-zone VPC](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-example-private-subnets-nat.html) · [Subnet sizes](https://docs.aws.amazon.com/vpc/latest/userguide/subnet-sizing.html) · [Route tables](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Route_Tables.html) · [VPC security](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Security.html)

**Finish Day 2** • Capture the missing default route and the four successful checks after recovery. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 3](#day-3)

---

## Day 3

### EC2 and Linux

**Goal** • Launch a mock instance, tag it, stop it, start it and request termination.

**Keep as evidence** • Record the three state checks and separately verify a real Linux listener on your VM.

[Original lesson](AWS-EC2.md) · [Interview questions](#interview-3) · [Course map](#course-map)

## EC2 in plain English

Elastic Compute Cloud provides virtual servers. Think of building a Linux VM in VMware. You choose an image, CPU and RAM, a network and disks. AWS also gives the server an API identity, places it in a specific Availability Zone and lets automation replace it. The goal today is to separate **instance state**, **operating-system health** and **application health**.

| Decision | Choose it because | Check before launch |
|---|---|---|
| AMI | Supplies the boot image and block device mapping | Publisher, patch date, Region and CPU architecture |
| Instance type | Sets compute, memory and network capabilities | CPU demand, memory working set, network and EBS limits |
| Subnet and ENI | Determine zone and network identity | Free IPs, routes, private address, DNS |
| Security groups | Allow selected traffic at network interfaces | Allow the app port from the load balancer group |
| EBS root and data disks | Provide persistent block devices | Size, encryption, backup and delete-on-termination settings |
| Instance profile | Supplies an IAM role for the application | Test permissions using the workload identity |
| User data | Starts operating-system initialization | Idempotence, dependency access, logs and no embedded secrets |
| Launch template | Versions repeatable settings for replacement | Approved AMI, bootstrap, role, metadata settings and rollback version |

```mermaid
flowchart TD
  T[Launch template] --> A[EC2 in private subnet]
  L[ALB security group] -->|TCP 8000| N[Application ENI]
  N --> A
  A --> B[EBS root volume]
  A --> D[EBS data volume]
  A --> R[Instance profile role]
  R -->|Read permitted reports| S[S3]
  A --> M[Guest monitoring agent]
```

### Select capacity and cost

Start with a general-purpose family for a balanced web service. Burstable T instances suit variable CPU demand. Monitor credits and surplus credit charges where applicable. Consider C for compute-heavy workers, R for memory-heavy services and G or P for compatible GPU workloads. Compare performance per completed request. An ARM image also needs compatible binaries and container images.

Use On-Demand for flexibility, commitments for a measured baseline and Spot for interruption-tolerant capacity. Compare costs over the full workload including storage, network transfer, public IPv4 and monitoring. Stopping an instance can leave billable resources.

### Learn the lifecycle

```mermaid
stateDiagram-v2
    [*] --> Pending
    Pending --> Running
    Running --> Running: reboot
    Running --> Stopping: stop
    Stopping --> Stopped
    Stopped --> Pending: start
    Running --> ShuttingDown: terminate
    Stopped --> ShuttingDown: terminate
    ShuttingDown --> Terminated
    Terminated --> [*]
```

| Operation | Key consequence |
|---|---|
| Reboot | Guest restarts on the same host under normal operation. RAM contents are lost. |
| Stop and start | Supported EBS-backed instance retains the ID and primary private address. Host may change. Auto-assigned public IPv4 generally changes. Instance-store data is lost. |
| Terminate | Irreversible instance deletion. EBS retention follows each volume setting. An Auto Scaling group may create a replacement. |
| Replace | A new instance boots from the intended template. Local edits and identity assumptions may disappear. |

## Floci lifecycle lab

**Prerequisites** • Bash, Docker with a local daemon, AWS CLI v2, curl, free port 14568 and permission to pull the Floci image. This lab creates an isolated emulator, independent of existing Floci on 4566. The Floci mock mode stores instance records. It does not run SSH, cloud-init, systemd or real EC2 workloads. No AWS account is required.

**Automatic run** • From the updated repository root use these commands.

```bash
cat 07-AWS/floci-ec2-lab.sh
bash 07-AWS/floci-ec2-lab.sh
```

**Manual run** • Choose this instead of automatic mode to practise typing commands. First enter a disposable shell by typing `bash`. Paste each complete block in order. Strict error handling can exit this shell. Keep the endpoint fixed to loopback. Never substitute a production instance ID.

### 1. Start an isolated emulator

Docker publishes the AWS emulator only on loopback. The EXIT trap stops only the container created here. The first run may pull an image. Save the image digest for reproducibility.

```bash
#!/usr/bin/env bash
set -euo pipefail
for t in docker aws curl; do
  command -v "$t" >/dev/null || { echo "Missing $t"; exit 1; }
done
docker version >/dev/null
aws --version
cid=$(docker run -d --rm -p 127.0.0.1:14568:4566 \
  -e FLOCI_SERVICES_EC2_MOCK=true floci/floci:latest)
echo "Temporary emulator $cid"
trap 'docker stop "$cid" >/dev/null || echo "Inspect $cid"' EXIT
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
for n in {1..30}; do
  if curl -fs --max-time 2 http://127.0.0.1:14568/_floci/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 3 http://127.0.0.1:14568/_floci/health
echo
```

### 2. Build a private subnet and security group

The ec function pins every request to Floci. field extracts an output value with a JMESPath query. VPC, subnet and group IDs come from this run. No inbound SSH rule is needed.

```bash
unset AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SECURITY_TOKEN AWS_SESSION_TOKEN
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
ec() {
  aws --region us-east-1 --endpoint-url http://127.0.0.1:14568 ec2 "$@"
}
field() {
  local query=$1 result
  shift
  result=$(ec "$@" --query "$query" --output text) || return 1
  [[ -n "$result" && "$result" != None ]] || { echo "Missing $query" >&2; return 1; }
  echo "$result"
}
vpc=$(field Vpc.VpcId create-vpc --cidr-block 10.20.0.0/16)
sub=$(field Subnet.SubnetId create-subnet --vpc-id "$vpc" \
  --availability-zone us-east-1a --cidr-block 10.20.11.0/24)
sg=$(field GroupId create-security-group --group-name ec2-study \
  --description "Day 3 private server" --vpc-id "$vpc")
echo "Network $vpc $sub $sg"
```

### 3. Launch one instance and apply tags

The image ID is a Floci Amazon Linux 2023 example. Real AMI IDs depend on Region and publisher. Instance tags help identify ownership and purpose. Never store secrets there.

```bash
id=$(field 'Instances[0].InstanceId' run-instances \
  --image-id ami-0abcdef1234567891 --instance-type t3.micro \
  --subnet-id "$sub" --security-group-ids "$sg" --count 1)
[[ "$id" == i-* ]] || { echo "Unexpected instance ID"; exit 1; }
ec create-tags --resources "$id" --tags Key=Name,Value=day03-api Key=Environment,Value=lab
echo "Created $id"
```

### 4. Inspect the record and verify readiness of the API state

RunInstances returns Instances directly. DescribeInstances nests them inside Reservations. A running state proves the API transition only. Inspect the subnet and tags.

```bash
expect_state() {
  local state attempt
  for attempt in {1..30}; do
    state=$(field 'Reservations[0].Instances[0].State.Name' describe-instances --instance-ids "$id") || return 1
    if [[ "$state" == "$1" ]]; then echo "PASS $id $state"; return 0; fi
    sleep 1
  done
  echo "Wanted $1, got $state" >&2
  return 1
}
expect_state running
ec describe-instances --instance-ids "$id" --output table \
  --query 'Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,IP:PrivateIpAddress,Subnet:SubnetId,State:State.Name}'
ec describe-tags --filters "Name=resource-id,Values=$id" --output table
```

### 5. Stop and start the same instance

Expect the same instance ID to report stopped and running. In production drain traffic first and confirm storage and Auto Scaling behavior before stopping anything.

```bash
ec stop-instances --instance-ids "$id"
expect_state stopped
ec start-instances --instance-ids "$id"
expect_state running
```

### 6. Terminate the disposable record

Run only inside this child shell. Check the termination response. Type `exit` after this block to remove the temporary container. Automatic mode cleans up on exit.

```bash
ec terminate-instances --instance-ids "$id"
echo "Termination requested for $id. The EXIT trap removes the temporary emulator."
```

**Success criteria** • The same ID appears in three PASS lines in order, running, stopped, running. The termination command must complete. Check cleanup with `docker ps --filter publish=14568`. If launch fails, check the image version, startup health, port collision and mock setting. The script has been checked with simulated responses. The live Floci run remains unverified.

## Investigate an unhealthy EC2 server

Start with impact, exact instance ID, Region, AZ, recent changes and whether other replicas can take load. Preserve logs before restarting. The commands below are inspections. Use authorized systems and redact sensitive output.

```mermaid
flowchart TD
  A[API unavailable] --> B{Instance running?}
  B -->|No| C[Lifecycle and scaling activity]
  B -->|Yes| D{Status checks healthy?}
  D -->|No| E[Host, guest or EBS evidence]
  D -->|Yes| F{Local request works?}
  F -->|No| G[Process, ports and dependencies]
  F -->|Yes| H[Target health and network path]
```

**Step A · Optional real AWS account.** Replace placeholders after verifying your read-only profile. These commands are separate from Floci.

```bash
ops() { aws --profile ops-readonly --region ap-south-1 --no-cli-pager "$@"; }
ops sts get-caller-identity
instance=i-REPLACE
ops ec2 describe-instances --instance-ids "$instance" \
  --query 'Reservations[].Instances[].[State.Name,InstanceType,Placement.AvailabilityZone,SubnetId,PrivateIpAddress]'
ops ec2 describe-instance-status --include-all-instances --instance-ids "$instance"
ops ec2 describe-volumes --filters "Name=attachment.instance-id,Values=$instance" \
  --query 'Volumes[].[VolumeId,State,Size,VolumeType]'
```

**Step B · Run on a Linux lab VM or approved guest.** Use your actual app port and health path.

```bash
uptime
nproc
free -h
vmstat 1 5
df -hT
df -i
lsblk -f
systemctl --failed
ss -lnt
ip route
journalctl -b -p err --no-pager | tail -20
curl --max-time 4 -sS -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:8000/health
```

The first vmstat row summarizes activity since boot. Compare subsequent samples. Check runnable tasks, blocked tasks, swap movement and I/O wait together. A 404 proves you reached an HTTP listener but may indicate the wrong health path. A local success still leaves the load balancer path untested.

**Step C · Match evidence to action.**

| Symptom | Investigate first | Verify recovery |
|---|---|---|
| System status fails | Underlying AWS host or network impairment. Check service events and healthy replicas. Follow approved recovery or replacement procedure. | Infrastructure checks pass and business requests succeed. |
| Instance check fails | Guest boot, memory pressure, filesystem errors, network configuration. Inspect console or recovery logs. | Guest reachable and critical services started. |
| Attached EBS check impaired | On supported instances inspect volume health, stalled I/O and kernel errors. Preserve data before recovery. | Application reads and writes complete normally. |
| User data failed | Check cloud-init status and /var/log/cloud-init-output.log privately. Check package repository access, DNS, IAM and bootstrap exit status. | A fresh launch from the corrected template succeeds. |
| SSH times out | Verify approved source, route, ACLs, SG, OS firewall and sshd listener. A private host may require Session Manager. | Intended access works without exposing port 22 broadly. |
| SSH permission denied | Confirm correct AMI username, key pair, ownership and permissions. Network connectivity already succeeded. | Authorized login succeeds. |
| CPU high or burst performance drops | Compare top processes, CPU credits, traffic and throttling. Avoid blind scaling if a job is looping. | Compare latency, CPU and completed requests. |
| Disk full | Check blocks and inodes, deleted open files and log growth. Follow the Day 4 storage path before extending. | Free space and service writes recover. |
| ALB unhealthy but localhost works | Check for loopback-only binding, target port, health matcher, SG source and readiness delay. | Target healthy and synthetic issue lookup passes. |
| S3 returns 403 | Inspect actual workload identity, action, key, endpoint and encryption policy. | Required read works and unrelated prefix remains denied. |

[Floci EC2 reference](https://floci.io/floci/services/ec2/) · [EC2 lifecycle](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html) · [Status checks](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/monitoring-system-instance-status-check.html)

## Interview 3

**Speak for one minute** • A server is running, but the API is down. What do you check first?

<details>
<summary>Check your reasoning</summary>

Separate the EC2 state, guest health and HTTP response. Verify from the customer path after recovery.

</details>

### Day 3 questions and answers

<details>
<summary>1. AMI or instance type?</summary>

The image supplies the initial OS and software. The instance type determines compute and networking capacity.

</details>

<details>
<summary>2. Stop versus terminate?</summary>

Stopping a supported EBS-backed instance preserves its EBS data. Termination removes the instance and deletes volumes configured for deletion.

</details>

<details>
<summary>3. What survives a replacement?</summary>

Only externalized or explicitly retained state. Rebuild local configuration from code.

</details>

<details>
<summary>4. What is user data?</summary>

Launch-time bootstrap input. Common Linux cloud-init configurations run scripts at first boot.

</details>

<details>
<summary>5. Why use an instance profile?</summary>

It supplies a workload role so the SDK can obtain temporary credentials.

</details>

<details>
<summary>6. System check versus instance check?</summary>

Start with underlying AWS infrastructure for the former and guest OS or network configuration for the latter.

</details>

<details>
<summary>7. Why use Session Manager?</summary>

It can provide audited administration without opening inbound SSH when the agent, IAM and endpoints work.

</details>

<details>
<summary>8. Which metric reveals guest RAM usage?</summary>

Collect guest memory with an agent. Basic EC2 CPU metrics alone cannot show it.

</details>

<details>
<summary>9. How do you patch a fleet?</summary>

Build an updated image, test a small batch, monitor service health and replace in stages.

</details>

<details>
<summary>10. Why might SSH fail while the API works?</summary>

SSH uses a different listener, credentials, source allow list and possibly a different route.

</details>

<details>
<summary>11. Does running mean ready?</summary>

No. Verify system checks, guest initialization and an application transaction separately.

</details>

<details>
<summary>12. What is an ENI?</summary>

A virtual network interface carrying addresses and associated security groups. Inspect the one receiving the traffic.

</details>

<details>
<summary>13. Why use IMDSv2?</summary>

Its session token requirement adds protection for instance metadata requests. Confirm SDK compatibility before requiring it.

</details>

<details>
<summary>14. Why does a T instance slow down?</summary>

Inspect CPU credits and credit mode alongside utilization. Sustained demand may warrant a different family.

</details>

<details>
<summary>15. How do you choose ARM or x86?</summary>

Check AMI architecture, application binaries and image platforms, then benchmark the actual workload.

</details>

<details>
<summary>16. What happens to a public IP on stop and start?</summary>

An auto-assigned public IPv4 generally changes. Use a stable service endpoint for clients.

</details>

<details>
<summary>17. Can Spot run a web service?</summary>

Yes with interruption handling, redundant capacity, draining and appropriate fallback. Avoid relying on one interruptible server.

</details>

<details>
<summary>18. Why did a stopped server get replaced?</summary>

Auto Scaling may treat it as unhealthy and restore desired capacity. Coordinate maintenance through the group.

</details>

<details>
<summary>19. How do you keep a data disk after termination?</summary>

Review DeleteOnTermination on the actual block mapping and maintain tested independent backups.

</details>

<details>
<summary>20. How would you investigate a failed boot?</summary>

Check status signals, console output, recent kernel or fstab changes and recovery options before modifying the root disk.

</details>

**Finish Day 3** • Record the three state checks and separately verify a real Linux listener on your VM. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 4](#day-4)

---

## Day 4

### EBS, S3 and EFS

**Goal** • Locate the filesystem hosting /var and verify an object round trip.

**Keep as evidence** • Draw the disk-to-mount mapping and save the byte comparison result.

[Original lesson](DAY-04-STORAGE.md) · [Interview questions](#interview-4) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
A[Data path] --> B{Storage interface?}
B -->|Block| C[EBS device]
C --> D[Optional partition and LVM]
D --> E[Filesystem]
B -->|Objects| F[S3 bucket and key]
B -->|Shared files| G[EFS mount target]
```

| Service | Storage interface | Typical use | First diagnostic |
|---|---|---|---|
| S3 | Object API | Reports and backups | Caller, bucket, object key and policy |
| EBS | Block device in an AZ | VM root or data disk | Device, partition, LVM and filesystem sizes |
| EFS | Shared NFS filesystem | Shared application files | Mount target, DNS, NFS port 2049 and file permissions |

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Trace the disk before changing it

```bash
findmnt -T /var
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
df -hT /var
df -i /var
du -xh --max-depth=1 /var | sort -rh | head
```

On a small lab machine compare source, free blocks, free inodes and directory sizes. Permission errors can make the total incomplete. On large production trees schedule scans carefully.

### 2. Check LVM and remote mounts

```bash
sudo pvs
sudo vgs
sudo lvs -o lv_name,vg_name,lv_size,devices
findmnt -t nfs,nfs4
```

Skip the first three if the VM has no LVM. An empty NFS result means there is no matching mount. An LV can span disks. Never detach a PV because a filesystem appears elsewhere.

### 3. Verify object storage in Floci

```bash
curl -fsS http://127.0.0.1:4566/_floci/health
cat 07-AWS/floci-s3-lab.sh
bash 07-AWS/floci-s3-lab.sh
```

The script creates a unique bucket, uploads a small record, downloads it, compares bytes and removes its objects. Verify the PASS message. A successful emulator call does not prove real IAM enforcement.

## Production troubleshooting

**EFS times out during mount** · Check DNS for the filesystem, a reachable mount target, security groups allowing TCP 2049 and return traffic. A permission error after mounting calls for ownership and access-point checks.

**Root is full but directories look small** · Compare df and du scope. Check deleted files held by open processes using sudo lsof +L1 if installed. Coordinate with the owning process before releasing handles.

## Applied scenario

Use EBS for block storage, S3 for objects and EFS for shared NFS files. For LVM inspect device, partition, physical volume, volume group, logical volume and filesystem in that order. The layer holding unused capacity determines the next operation.

- [ ] **Practical task** • Run `lsblk -f`, `findmnt -T /var`, `df -hT /var`, `df -i /var` and, on LVM hosts, `sudo pvs`, `sudo vgs`, `sudo lvs`. On your Floci host inspect and run [the S3 lab](floci-s3-lab.sh) with `bash 07-AWS/floci-s3-lab.sh`. Expect matching bytes after download.



**Incident practice** • An expanded EBS disk appears in lsblk but df is unchanged. Identify which layer still reports the old size. Back up and verify the device before any resize. An existing filesystem expansion normally needs no new fstab entry.

## Interview 4

**Speak for one minute** • Your disk grew but /var did not. What could explain it?

<details>
<summary>Check your reasoning</summary>

Compare device, partition, LVM and filesystem sizes. Identify the lagging layer before selecting a resize operation.

</details>

### Day 4 questions and answers

<details>
<summary>1. Why can /var grow with /?</summary>

When findmnt shows the same filesystem, the two paths share its free capacity.

</details>

<details>
<summary>2. Can VFree be zero while df shows free space?</summary>

Yes. LVM capacity may be assigned to an LV while files use only part of its filesystem.

</details>

<details>
<summary>3. XFS versus ext4 growth?</summary>

After the underlying device grows, XFS uses xfs_growfs on a mounted path. ext4 uses resize2fs on the device.

</details>

<details>
<summary>4. Can EBS attach directly across AZs?</summary>

The volume and target instance must be in the same AZ. Restore a snapshot into another AZ if needed.

</details>

<details>
<summary>5. Why use EFS?</summary>

Multiple clients can share a file hierarchy through NFS. Check mount targets, port 2049 and file permissions.

</details>

<details>
<summary>6. Is S3 a normal Linux disk?</summary>

It exposes bucket and object APIs. POSIX filesystem behavior cannot be assumed.

</details>

<details>
<summary>7. How can deleted objects be recovered?</summary>

With prior versioning, inspect versions and delete markers. Backups and retention controls may also help.

</details>

<details>
<summary>8. Why use lifecycle policies?</summary>

Transition or expire objects according to retention and retrieval needs.

</details>

<details>
<summary>9. How do you check a copy?</summary>

Compare content or a suitable checksum. Multipart S3 ETags are not always file MD5 hashes.

</details>

<details>
<summary>10. Why can df show full but du not explain it?</summary>

Check deleted open files, hidden mount contents, reserved blocks and filesystem scope.

</details>

<details>
<summary>11. EBS versus instance store?</summary>

EBS is network attached and can persist beyond the instance. Instance store is host-local and ephemeral.

</details>

<details>
<summary>12. Why gp3?</summary>

It allows capacity and provisioned performance to be selected separately within supported limits.

</details>

<details>
<summary>13. IOPS versus throughput?</summary>

IOPS counts operations per second. Throughput counts bytes per second. Request size connects the two.

</details>

<details>
<summary>14. Why can a larger disk still feel slow?</summary>

Check instance EBS limits, queue depth, latency and workload patterns.

</details>

<details>
<summary>15. How do you make a consistent database backup?</summary>

Coordinate writes with database-native backup procedures and test transaction recovery.

</details>

<details>
<summary>16. What is an S3 prefix?</summary>

The leading part of an object key. It can group objects without creating physical directories.

</details>

<details>
<summary>17. Why block public access?</summary>

It helps prevent accidental public exposure from permissive policies or ACLs.

</details>

<details>
<summary>18. Why can an EFS mount work but writes fail?</summary>

Inspect POSIX ownership, access points, mount options and permissions.

</details>

<details>
<summary>19. How do you prevent wrong-device operations?</summary>

Match the EBS volume ID to the guest device and mount point before changing storage.

</details>

<details>
<summary>20. What does an S3 gateway endpoint solve?</summary>

Private service routing. IAM and bucket authorization still apply.

</details>

**Finish Day 4** • Draw the disk-to-mount mapping and save the byte comparison result. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 5](#day-5)

---

## Day 5

### Load balancing and Auto Scaling

**Goal** • Calculate capacity after losing one zone and test the business endpoint.

**Keep as evidence** • Record surviving capacity and explain the false green homepage check.

[Original lesson](DAY-05-LOAD-BALANCING.md) · [Interview questions](#interview-5) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
C[Client] --> A[ALB listener]
A --> T[Target group]
T --> X[Healthy A]
T --> Y[Healthy B]
M[Demand metric] --> G[Auto Scaling group]
G --> X
G --> Y
```

An ALB uses HTTP rules for hosts and paths. An NLB handles transport-level traffic such as TCP and UDP. A listener accepts connections. A target group defines destinations and health checks. An Auto Scaling group manages minimum, desired and maximum capacity. Scaling needs time for boot and readiness.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Inspect a running lab service

```bash
ss -lnt
curl -sS --max-time 4 -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:18081/
```

Use the port of your local API. A connection failure means first check the process and bind address. A 404 means verify the path before blaming networking.

### 2. Calculate surviving capacity

```bash
python3 - <<'PY'
from math import ceil
for peak in (150,200,260):
    print(peak, "requests/s needs", ceil(peak/100), "targets per AZ for one-zone survival before margin")
PY
```

The result is 2, 2 and 3 respectively. At exactly 200 requests per second two surviving targets have no spare capacity.

### 3. Rehearse a misleading health check

```bash
python3 07-AWS/cloud-drill.py
```

Observe the root staying healthy while a dependency call fails. Define a lightweight readiness path and a separate end-to-end probe.

## Production troubleshooting

**Targets remain unhealthy** · Compare target port and listener protocol, health path, response matcher, SG source and startup duration. Test from an approved in-network client.

**Scale-out does not reduce latency** · Check the maximum size, launch failures, subnet capacity and database pool saturation. A larger fleet can worsen a constrained database.

## Applied scenario

A listener receives connections. Rules select a target group. Health checks determine target eligibility. An Auto Scaling group maintains capacity using a launch template and scaling policies. Plan enough spare capacity during updates.

- [ ] **Practical task** • Draw two AZs with two targets each. At 100 requests per second per target, calculate one-AZ capacity. Replay `python3 07-AWS/cloud-drill.py` to see why checking only / can miss a broken issue API. This simulates application behavior locally.



**Incident practice** • A deployment creates 502 responses. Identify whether the ALB or target generated them using logs. Check protocol mismatch, connection resets, malformed responses and the new revision. Drain or revert the faulty revision and verify a business request.

## Interview 5

**Speak for one minute** • Why can scaling increase latency?

<details>
<summary>Check your reasoning</summary>

Check connection pools and shared dependencies. More replicas can push a constrained database past its limit.

</details>

### Day 5 questions and answers

<details>
<summary>1. ALB versus NLB?</summary>

ALB understands HTTP hosts and paths. NLB handles transport connections such as TCP and UDP.

</details>

<details>
<summary>2. Does a healthy target prove the entire app works?</summary>

Only the configured health check passed. Add a synthetic transaction.

</details>

<details>
<summary>3. How much capacity remains in the exercise?</summary>

Two targets remain, or 200 requests per second before safety margin.

</details>

<details>
<summary>4. What is desired capacity?</summary>

The current target instance count bounded by minimum and maximum settings.

</details>

<details>
<summary>5. Why use warmup?</summary>

New capacity needs time to initialize before its metrics represent steady operation.

</details>

<details>
<summary>6. Why drain a target?</summary>

Give in-flight work time to finish before stopping the process.

</details>

<details>
<summary>7. What does an ALB 504 suggest?</summary>

Check connection and response timeouts, target saturation and slow downstream work.

</details>

<details>
<summary>8. What if all registered targets are unhealthy?</summary>

An ALB can fail open. Do not assume all traffic will stop.

</details>

<details>
<summary>9. Why scale on request count?</summary>

When work per request is stable it may track demand better than CPU.

</details>

<details>
<summary>10. How do you avoid sticky-session problems?</summary>

Store shared session state outside instances or use a suitable token design.

</details>

<details>
<summary>11. What is a listener?</summary>

A protocol and port on the load balancer that accepts connections and applies forwarding rules.

</details>

<details>
<summary>12. How do you route two apps on one ALB?</summary>

Use host or path rules and separate target groups with correct priorities.

</details>

<details>
<summary>13. What is a target health matcher?</summary>

The response codes considered successful. Match genuine readiness, not arbitrary server errors.

</details>

<details>
<summary>14. Why can an apparently healthy ASG contain broken apps?</summary>

Compute checks may pass when the application fails. Configure appropriate health integration.

</details>

<details>
<summary>15. What if desired equals maximum?</summary>

Further scale-out is constrained. Review quotas, subnet space and downstream capacity before raising it.

</details>

<details>
<summary>16. What is target tracking?</summary>

A policy adjusting capacity to maintain a chosen metric near a target.

</details>

<details>
<summary>17. What is health check grace time?</summary>

A window before Auto Scaling acts on certain health failures for a new instance.

</details>

<details>
<summary>18. How do you distinguish ALB and app errors?</summary>

Compare ALB and target status codes in access logs and related metrics.

</details>

<details>
<summary>19. Why would new targets fail only in one AZ?</summary>

Compare subnet routing, ACLs, AZ enablement and deployment versions.

</details>

<details>
<summary>20. Why cap scaling?</summary>

Control cost and protect limited dependencies while preserving an escalation path.

</details>

**Finish Day 5** • Record surviving capacity and explain the false green homepage check. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 6](#day-6)

---

## Day 6

### DNS, ACM and RDS

**Goal** • Separate DNS, certificate, HTTP and database failures.

**Keep as evidence** • Write down the DNS TTL, certificate expiry and safe pool size for twelve replicas.

[Original lesson](DAY-06-DNS-RDS.md) · [Interview questions](#interview-6) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
C[Client] -->|Resolve| D[Route 53]
C -->|TLS| L[ALB and ACM]
L --> A[Application]
A --> W[RDS writer]
W -. replication .-> R[Standby]
```

Route 53 hosts DNS records. An alias can point a domain to an ALB or CloudFront. ACM manages certificates for supported integrations. CloudFront caches eligible content near clients. The cache key determines which requests share a response. Keep personalized responses out of a shared cache unless securely partitioned.

Use a relational database for joins, constraints and transactions such as issue ownership. Aurora provides MySQL-compatible or PostgreSQL-compatible clusters. DynamoDB models known access patterns with partition and optional sort keys. A badly distributed partition key can concentrate traffic.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Resolve an example domain

```bash
dig +short example.com A
dig example.com A +noall +answer
```

Compare the record type, address and remaining TTL. A missing dig command means your lab needs DNS utilities.

### 2. Inspect TLS without sending credentials

```bash
openssl s_client -connect example.com:443 -servername example.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates
curl -IsS --max-time 10 https://example.com/
```

Read the certificate dates and HTTP status. Certificate display alone does not validate trust. Curl normally performs verification.

### 3. Budget database connections

```bash
python3 - <<'PY'
for replicas in (4,12):
    print(replicas, "replicas demand", replicas*20, "connections, available budget", 200-20)
PY
```

With a 200-connection limit and 20 reserved, 240 exceeds the budget by 60. Twelve replicas can use at most 15 each under these assumptions.

## Production troubleshooting

**New domain gives the wrong certificate** · Inspect SNI, certificate names, listener attachment and destination DNS. ACM validation alone does not attach the certificate.

**Database connections are refused** · Separate DNS and TCP reachability from login failure. Review max connections, pool wait and active queries before restarting a database.

## Applied scenario

DNS resolves the service name. TLS verifies the hostname and protects the connection. The application connects to its database endpoint separately. Use private database subnets and restrict access to application identities and network paths.

- [ ] **Practical task** • Try `dig +short example.com A` and `curl -IsS --max-time 10 https://example.com/`. Draw an alias to an ALB and a PostgreSQL endpoint behind the app. Calculate the effect of scaling 4 replicas to 12 at 20 database connections each.



**Incident practice** • After failover, the application keeps using an old database IP. Check resolver caching, pool lifetime, endpoint use and reconnection behavior. Restore a healthy pool and confirm a synthetic read and write in a sandbox.

## Interview 6

**Speak for one minute** • The hostname resolves but the browser reports a certificate error. Why?

<details>
<summary>Check your reasoning</summary>

Check hostname coverage, certificate chain, listener selection and expiry before changing DNS.

</details>

### Day 6 questions and answers

<details>
<summary>1. Alias versus CNAME?</summary>

Route 53 aliases can target supported AWS resources at a zone apex. A CNAME cannot occupy the apex.

</details>

<details>
<summary>2. What does TTL control?</summary>

How long a recursive resolver can normally cache an answer.

</details>

<details>
<summary>3. Why can DNS work while HTTPS fails?</summary>

Check hostname coverage, certificate chain, expiry and listener configuration.

</details>

<details>
<summary>4. Where should an ALB certificate be?</summary>

In the Region of the ALB. CloudFront viewer certificates in ACM use us-east-1.

</details>

<details>
<summary>5. Why keep ACM DNS validation records?</summary>

They support continued domain validation for eligible managed renewal.

</details>

<details>
<summary>6. How many connections in this exercise?</summary>

Potential demand rises from 80 to 240. Compare against the DB limit and reserve administrative capacity.

</details>

<details>
<summary>7. Multi-AZ or read replica?</summary>

Traditional Multi-AZ DB instance standby supports failover. A read replica serves reads. Multi-AZ DB clusters also have readable instances.

</details>

<details>
<summary>8. Why might reads appear stale?</summary>

Replica lag or application caching. Read from the writer when consistency requires it.

</details>

<details>
<summary>9. What does point-in-time restore produce?</summary>

A separate restored database resource. Validate it before changing the application endpoint.

</details>

<details>
<summary>10. Why is database TCP success insufficient?</summary>

Credentials, TLS policy, database privileges and query health are separate checks.

</details>

<details>
<summary>11. Public versus private hosted zone?</summary>

Public records use public DNS delegation. Private records resolve in associated VPC contexts.

</details>

<details>
<summary>12. What is weighted routing?</summary>

It distributes DNS answers by configured weights. Caching means request ratios can differ.

</details>

<details>
<summary>13. What does NXDOMAIN mean?</summary>

The queried name does not exist according to the responding DNS view. Check the zone and negative cache.

</details>

<details>
<summary>14. What is SNI?</summary>

The client indicates a hostname during TLS negotiation so the server can select a certificate.

</details>

<details>
<summary>15. Why keep RDS private?</summary>

Only the application and controlled administration paths need database connectivity.

</details>

<details>
<summary>16. Why use a connection pool?</summary>

Reuse connections while bounding simultaneous demand on the database.

</details>

<details>
<summary>17. Why does a new password break only some replicas?</summary>

Cached credentials or existing sessions differ. Verify refresh behavior and pool recycling.

</details>

<details>
<summary>18. How do you investigate a slow query?</summary>

Correlate execution plans, waits, locks, indexes and data volume.

</details>

<details>
<summary>19. When choose DynamoDB?</summary>

For predictable key-driven access patterns where partition design suits the workload.

</details>

<details>
<summary>20. How do you verify failover?</summary>

Measure reconnection, data correctness and recovery time from the application's perspective.

</details>

**Finish Day 6** • Write down the DNS TTL, certificate expiry and safe pool size for twelve replicas. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 7](#day-7)

---

## Day 7

### Terraform foundations

**Goal** • Calculate six subnet CIDRs and reject a duplicate input.

**Keep as evidence** • Keep the valid output and the validation message for the invalid plan.

[Original lesson](DAY-07-TERRAFORM.md) · [Interview questions](#interview-7) · [Course map](#course-map)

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

## Interview 7

**Speak for one minute** • How do you prove this exercise creates no cloud resources?

<details>
<summary>Check your reasoning</summary>

Show the output-only configuration and explain what the plan contains.

</details>

### Day 7 questions and answers

<details>
<summary>1. What is HCL?</summary>

Terraform's configuration language for describing values and infrastructure.

</details>

<details>
<summary>2. What does init do?</summary>

Prepares the working directory, dependencies and configured backend unless disabled.

</details>

<details>
<summary>3. Does validate test AWS access?</summary>

No. It checks configuration consistency and syntax.

</details>

<details>
<summary>4. Does plan normally deploy infrastructure?</summary>

No. It proposes operations. Providers may still read live resources.

</details>

<details>
<summary>5. What does cidrsubnet do here?</summary>

It adds eight prefix bits to /16 and chooses a /24 by index.

</details>

<details>
<summary>6. Why validate inputs?</summary>

Catch duplicates or out-of-range values before deployment.

</details>

<details>
<summary>7. What is a variable?</summary>

An input that lets callers supply configuration values.

</details>

<details>
<summary>8. What is an output?</summary>

A named result exposed by a configuration.

</details>

<details>
<summary>9. Why use a module?</summary>

Package a repeatable design with defined inputs and outputs.

</details>

<details>
<summary>10. Does the sample create a subnet?</summary>

No. It computes address strings. A provider resource would be needed to create real subnets.

</details>

<details>
<summary>11. What is a provider?</summary>

A plugin that interacts with resource APIs and exposes resources and data sources.

</details>

<details>
<summary>12. Resource versus data source?</summary>

A resource manages an object's lifecycle. A data source reads information.

</details>

<details>
<summary>13. What is a local value?</summary>

A named expression reused inside the module.

</details>

<details>
<summary>14. What creates dependency order?</summary>

References usually imply dependencies. Use explicit dependencies for necessary hidden relationships.

</details>

<details>
<summary>15. Why use for_each?</summary>

Stable meaningful keys reduce changes caused by reordering a list.

</details>

<details>
<summary>16. Why use fmt in CI?</summary>

It checks a consistent style and keeps diffs easier to review.

</details>

<details>
<summary>17. What is an unknown value in a plan?</summary>

A result the provider cannot determine until a later operation.

</details>

<details>
<summary>18. How do you select environment inputs?</summary>

Use reviewed input files or pipeline variables and verify account and state scope.

</details>

<details>
<summary>19. What makes a module interface useful?</summary>

Clear input types, validation, outputs and documented assumptions.

</details>

<details>
<summary>20. How do you prove idempotence?</summary>

Run the same plan after a successful deployment and investigate any unexpected changes.

</details>

**Finish Day 7** • Keep the valid output and the validation message for the invalid plan. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 8](#day-8)

---

## Day 8

### Terraform state

**Goal** • Compare recorded outputs with a proposed change.

**Keep as evidence** • Record the old index, proposed index and unchanged output before applying anything further.

[Original lesson](DAY-08-TERRAFORM-STATE.md) · [Interview questions](#interview-8) · [Course map](#course-map)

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

## Interview 8

**Speak for one minute** • A plan wants to destroy a database. What do you do?

<details>
<summary>Check your reasoning</summary>

Pause and verify the account, backend, object mapping, change reason and recovery options.

</details>

### Day 8 questions and answers

<details>
<summary>1. What is drift?</summary>

A difference between actual infrastructure and intended configuration.

</details>

<details>
<summary>2. Why use remote state?</summary>

Teams need a shared, access-controlled source of resource mappings.

</details>

<details>
<summary>3. Why lock state?</summary>

Prevent concurrent writers from corrupting shared state.

</details>

<details>
<summary>4. When is force-unlock appropriate?</summary>

Only after proving the owning operation is gone and verifying the lock identity.

</details>

<details>
<summary>5. Does sensitive remove data from state?</summary>

No. It mainly controls presentation. Protect the stored data.

</details>

<details>
<summary>6. What does import do?</summary>

Associates an existing object with a Terraform address. Reconcile configuration before applying changes.

</details>

<details>
<summary>7. How do you rename safely?</summary>

Use an appropriate moved block and check the plan for unintended replacement.

</details>

<details>
<summary>8. What is a saved plan?</summary>

A reviewable set of proposed operations that should be protected like sensitive state.

</details>

<details>
<summary>9. Why pin provider versions?</summary>

Reduce unexpected changes and separately review upgrades.

</details>

<details>
<summary>10. How do you roll back?</summary>

Review a corrective configuration and fresh plan. Restoring state alone does not restore destroyed data.

</details>

<details>
<summary>11. Why avoid editing state JSON?</summary>

Manual edits can break object mappings or lose metadata. Prefer reviewed Terraform operations.

</details>

<details>
<summary>12. Does a workspace guarantee isolation?</summary>

Separate state alone does not enforce account or credential boundaries.

</details>

<details>
<summary>13. What is a backend?</summary>

The mechanism Terraform uses to store state and potentially coordinate operations.

</details>

<details>
<summary>14. Why check the account before planning?</summary>

Correct configuration with wrong credentials can target an unintended environment.

</details>

<details>
<summary>15. What does refresh-only show?</summary>

How recorded state and outputs would change to match observed remote objects.

</details>

<details>
<summary>16. Why avoid routine targeted plans?</summary>

They can omit related changes and hide overall drift.

</details>

<details>
<summary>17. How do you treat a stale plan?</summary>

Regenerate against current state and obtain fresh review.

</details>

<details>
<summary>18. Can create-before-destroy always work?</summary>

No. Unique names, quotas or incompatible dependencies can prevent coexistence.

</details>

<details>
<summary>19. What is prevent_destroy for?</summary>

It blocks certain destructive plans while configured. It is not a backup.

</details>

<details>
<summary>20. How do you respond to a failed apply?</summary>

Inspect completed operations, current state and provider errors. Replan before retrying.

</details>

**Finish Day 8** • Record the old index, proposed index and unchanged output before applying anything further. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 9](#day-9)

---

## Day 9

### Jenkins and CI

**Goal** • Make a failed test block publication.

**Keep as evidence** • Save the commit identifier, failed stage and successful rerun.

[Original lesson](DAY-09-JENKINS.md) · [Interview questions](#interview-9) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
G[Git push] --> A[Linux agent]
A --> S{Syntax check}
S -->|Pass| T[Recovery test]
S -->|Fail| F[Stop build]
T --> R[Archive evidence]
```

CI runs tests and builds an artifact. Delivery promotes a tested artifact through environments. Jenkins and GitHub Actions orchestrate jobs. CodePipeline can coordinate stages, CodeBuild can build and test, and CodeDeploy supports deployment strategies for supported targets. Use temporary cloud credentials and separate trusted deployment jobs from untrusted pull requests.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Verify the checkout

```bash
git status --short
git rev-parse --short HEAD
python3 --version
```

Record the exact revision and interpreter. The agent must have Git, Python 3 and access to the checkout.

### 2. Run the same tests locally

```bash
python3 -m py_compile 07-AWS/cloud-drill.py
python3 07-AWS/cloud-drill.py
```

A zero exit means the drill detected and recovered from its intentional fault. The simulator is a pipeline exercise, not a complete application test suite.

### 3. Rehearse a failed build locally

```bash
if python3 -c 'raise SystemExit(1)'; then echo publish; else echo "Blocked release"; fi
```

Only Blocked release should print. In Jenkins use the example below on a lab branch and inspect the failing stage before allowing promotion.

## Production troubleshooting

**No Linux agent accepts work** · Check the label, online status, executor count and queue restrictions. An offline worker does not indicate a syntax failure.

**Checkout works locally but fails in CI** · Compare job credentials, branch ref and network path from the worker. Keep deploy credentials out of test logs.

## Applied scenario

A Jenkinsfile defines the pipeline in Git. Agents execute stages. Separate compilation and tests from privileged publishing and deployment. For a Python API, test the code and build an image from the reviewed commit.

- [ ] **Practical task** • In a disposable checkout with Jenkins configured, place the sample pipeline below in a practice branch. Use a Linux agent with Python 3. Make a test fail locally and confirm the job stops. This example tests the simulator only.

```groovy
pipeline {
    agent { label 'linux' }
    stages {
        stage('Check syntax') {
            steps { sh 'python3 -m py_compile 07-AWS/cloud-drill.py' }
        }
        stage('Check recovery') {
            steps { sh 'python3 07-AWS/cloud-drill.py' }
        }
    }
}
```

**Incident practice** • A build passes locally but fails on an agent. Compare working directory, tool versions, dependency lock files, environment and agent permissions. Reproduce from a clean checkout before clearing caches.

## Interview 9

**Speak for one minute** • Why does the same test fail only in Jenkins?

<details>
<summary>Check your reasoning</summary>

Compare checkout, runtime, environment, permissions and dependencies on a clean agent.

</details>

### Day 9 questions and answers

<details>
<summary>1. Controller versus agent?</summary>

The controller coordinates work. Agents run build steps.

</details>

<details>
<summary>2. Why store Jenkinsfile in Git?</summary>

Review pipeline changes alongside application changes.

</details>

<details>
<summary>3. What is a stage?</summary>

A named phase such as build, test or publish.

</details>

<details>
<summary>4. How does a shell failure affect a build?</summary>

A nonzero exit normally fails the Jenkins sh step unless handled.

</details>

<details>
<summary>5. Why use isolated agents?</summary>

Reduce stale workspace effects and exposure between builds.

</details>

<details>
<summary>6. How do you protect secrets?</summary>

Use scoped credentials, short-lived roles and trusted jobs. Avoid printing secrets.

</details>

<details>
<summary>7. Why avoid deploying from arbitrary pull requests?</summary>

Untrusted changes can run code with the job's permissions.

</details>

<details>
<summary>8. Cache or artifact?</summary>

A cache accelerates future work. An artifact is a build output used later.

</details>

<details>
<summary>9. How do you trace a build?</summary>

Record source commit, build ID, test results and artifact digest.

</details>

<details>
<summary>10. How do you reduce flaky tests?</summary>

Isolate inputs and timing, preserve logs and fix nondeterministic dependencies.

</details>

<details>
<summary>11. How do Jenkins triggers work?</summary>

Webhooks or schedules start jobs. Verify delivery logs and branch filters when builds are missing.

</details>

<details>
<summary>12. Why is a job queued?</summary>

Look for unavailable executors, offline agents, incompatible labels or concurrency limits.

</details>

<details>
<summary>13. What is a flaky test?</summary>

One that changes result without a relevant code change. Check timing, external dependencies and shared state.

</details>

<details>
<summary>14. Why add a timeout?</summary>

Prevent stuck calls from occupying an agent indefinitely.

</details>

<details>
<summary>15. How should parallel jobs share outputs?</summary>

Use explicit artifact transfer and isolated directories to avoid races.

</details>

<details>
<summary>16. Why collect test reports after failure?</summary>

The failure evidence is often the most valuable output for developers.

</details>

<details>
<summary>17. Why is masking insufficient?</summary>

A job with secret access can still expose transformed values. Limit the trust boundary.

</details>

<details>
<summary>18. Where do approval gates belong?</summary>

Before privileged changes, with trusted reviewers and the exact artifact identity.

</details>

<details>
<summary>19. Which Jenkins permission matters for deployment?</summary>

Restrict job configuration, build triggers and credentials to appropriate identities.

</details>

<details>
<summary>20. Why archive a build manifest?</summary>

It links source, dependencies, test evidence and digest for incident response.

</details>

**Finish Day 9** • Save the commit identifier, failed stage and successful rerun. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 10](#day-10)

---

## Day 10

### CI/CD, ECR and ECS

**Goal** • Identify the image that is running and plan a rollback.

**Keep as evidence** • Explain the relationship between the build revision, image digest and task revision.

[Original lesson](DAY-10-ECS.md) · [Interview questions](#interview-10) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
B[Trusted build] --> E[ECR digest]
E --> R[Task revision]
R --> T[ECS tasks]
T --> H{Ready?}
H -->|No| P[Restore prior revision]
H -->|Yes| L[Serve traffic]
```

ECR stores container images. ECS uses task definitions and services. Fargate supplies managed compute. EKS runs a managed Kubernetes control plane. Learn Kubernetes Deployments, Services, probes, requests, limits and persistent storage locally before paying for a cluster.

CI runs tests and builds an artifact. Delivery promotes a tested artifact through environments. Jenkins and GitHub Actions orchestrate jobs. CodePipeline can coordinate stages, CodeBuild can build and test, and CodeDeploy supports deployment strategies for supported targets. Use temporary cloud credentials and separate trusted deployment jobs from untrusted pull requests.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Identify the deployed image locally

```bash
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
docker image ls
```

Pick an existing lab image. Check the running container and tag before looking at repository digests.

### 2. Read the local manifest information

```bash
image=issue-api-lab:local
docker image inspect "$image" --format '{{.Architecture}} {{.Id}} {{json .RepoDigests}}'
```

Replace the image with your own if necessary. A local image ID is not proof of the pushed registry digest.

### 3. Compare with a real sandbox if available

```bash
aws --profile lab-readonly --region ap-south-1 sts get-caller-identity
aws --profile lab-readonly --region ap-south-1 ecs list-clusters
aws --profile lab-readonly --region ap-south-1 ecr describe-repositories --query 'repositories[].repositoryName'
```

Optional real AWS reads. Skip if using only Floci. Use a verified sandbox identity. Empty results can mean the wrong Region.

## Production troubleshooting

**CannotPullContainerError** · Read the stopped task reason. Check image existence, platform, execution role, ECR reachability and access to S3 image layers.

**Container starts but cannot read S3** · Inspect the application task role, exact key, endpoint policy and KMS permissions. Changing the execution role alone will not grant runtime SDK permissions.

## Applied scenario

Push a tested image to ECR. Register an ECS task definition revision and update the service with a reviewed deployment strategy. Fargate runs tasks without managing EC2 worker hosts. Keep execution and application permissions separate.

- [ ] **Practical task** • Run `docker ps`, `docker image ls` and `docker stats --no-stream` locally. For an existing image run `docker image inspect IMAGE_NAME --format '{{json .RepoDigests}}'`. A local build may have no registry digest. Write the release checks from the diagram below.

```mermaid
flowchart TD
  G[Reviewed commit] --> T[Tests and scan]
  T --> P[Push ECR image]
  P --> S[Deploy digest to staging]
  S --> C{Business check passes?}
  C -->|No| F[Stop]
  C -->|Yes| A[Approved ECS rollout]
  A --> M{Healthy?}
  M -->|No| R[Revert revision]
  M -->|Yes| D[Complete]
```

**Incident practice** • An ECS deployment stalls. Inspect service events and stopped reasons. Separate pull or secret retrieval errors from a running app that fails ALB checks. Roll back a faulty revision only when compatible with current data.

## Interview 10

**Speak for one minute** • The image pulls but report reads fail. Which role do you inspect?

<details>
<summary>Check your reasoning</summary>

Start with the task role for the application and check S3 permissions. Pulling the image used a different permission path.

</details>

### Day 10 questions and answers

<details>
<summary>1. Tag versus digest?</summary>

A tag can move. A digest identifies specific content.

</details>

<details>
<summary>2. Why build once?</summary>

Staging and production should test and run the same artifact.

</details>

<details>
<summary>3. What is a task definition?</summary>

A versioned description of containers, resources, networking and roles.

</details>

<details>
<summary>4. Task versus service?</summary>

A task is a running instantiation. A service maintains desired tasks.

</details>

<details>
<summary>5. Which role pulls a Fargate image?</summary>

The execution role. Applications call AWS with the task role.

</details>

<details>
<summary>6. How does private ECR access work?</summary>

Provide appropriate NAT or endpoints for ECR and S3 layers, plus required permissions.

</details>

<details>
<summary>7. Why is a container unreachable?</summary>

Check binding address, container port, target group port and task security group.

</details>

<details>
<summary>8. Rolling versus blue-green?</summary>

Rolling replaces batches. Blue-green shifts traffic between separate environments.

</details>

<details>
<summary>9. What should block promotion?</summary>

Failed tests, policy violations, unhealthy targets or business regression.

</details>

<details>
<summary>10. How do you recover?</summary>

Restore a known good compatible task definition and verify customer-facing behavior.

</details>

<details>
<summary>11. What is ECR?</summary>

A container registry that stores image manifests and layers with repository access controls.

</details>

<details>
<summary>12. Why can image architecture matter?</summary>

A binary built only for ARM can fail on an x86 worker. Check the manifest.

</details>

<details>
<summary>13. How does a canary reduce risk?</summary>

Expose a small population first and compare failure rates with a baseline.

</details>

<details>
<summary>14. How does task networking affect security?</summary>

With awsvpc, tasks have ENIs and security groups controlling their connections.

</details>

<details>
<summary>15. Which ALB target type suits awsvpc tasks?</summary>

Use IP targets because registration uses task IP addresses.

</details>

<details>
<summary>16. Why use separate build and release identities?</summary>

Building code does not require authority to change production.

</details>

<details>
<summary>17. What happens when an essential container exits?</summary>

The task stops and the service may launch a replacement to maintain capacity.

</details>

<details>
<summary>18. What is a deployment circuit breaker?</summary>

For supported ECS rolling deployments it detects failed launches or health progression and can trigger rollback.

</details>

<details>
<summary>19. How do you rotate injected secrets?</summary>

Refresh tasks safely when values are loaded at startup and verify the new sessions.

</details>

<details>
<summary>20. How do you handle incompatible schema changes?</summary>

Expand the schema compatibly, migrate data, switch applications and remove old fields later.

</details>

**Finish Day 10** • Explain the relationship between the build revision, image digest and task revision. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 11](#day-11)

---

## Day 11

### Kubernetes and EKS

**Goal** • Trace a Service to ready Pods.

**Keep as evidence** • Save the namespace, matching labels and ready endpoint count before cleanup.

[Original lesson](DAY-11-KUBERNETES.md) · [Interview questions](#interview-11) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
I[Ingress] --> S[Service]
S --> E[EndpointSlices]
E --> A[Ready Pod A]
E --> B[Ready Pod B]
D[Deployment] --> R[ReplicaSet]
R --> A
R --> B
```

ECR stores container images. ECS uses task definitions and services. Fargate supplies managed compute. EKS runs a managed Kubernetes control plane. Learn Kubernetes Deployments, Services, probes, requests, limits and persistent storage locally before paying for a cluster.

Helm packages Kubernetes templates and values. Argo CD compares the declared Git state with cluster state and can reconcile differences. A platform team can provide tested defaults for resource limits, telemetry, identity and deployment checks.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Check the selected cluster

```bash
kubectl config current-context
kubectl cluster-info
```

Only continue on your intended local kind or minikube practice cluster. Do not create resources in an unknown context.

### 2. Create a unique isolated exercise

```bash
ns=study-$(date +%s)
kubectl create namespace "$ns" && kubectl -n "$ns" create deployment web --image=nginx:alpine --replicas=2
kubectl -n "$ns" expose deployment web --port=80 --target-port=80
kubectl -n "$ns" rollout status deployment/web --timeout=120s
```

Stop if the namespace creation failed. The cluster needs registry access. This exercise uses a public example image. Pin reviewed digests for production.

### 3. Check traffic eligibility and clean up

```bash
kubectl -n "$ns" get pods --show-labels
kubectl -n "$ns" get svc,endpointslices
kubectl -n "$ns" describe deployment web
echo "$ns"
```

Expect two ready Pod addresses. When finished, only if this run created that namespace and it contains solely this exercise, use `kubectl delete namespace "$ns"`.

## Production troubleshooting

**No ready endpoints** · Compare selectors and Pod labels, then readiness and target port. A running Pod can still be excluded from traffic.

**Pod cannot start** · Inspect events before restarting. Distinguish scheduling, image download and application termination using describe and previous container logs.

## Applied scenario

A Deployment manages desired replicas using ReplicaSets. Pods run containers. A Service selects matching Pods, and EndpointSlices represent destinations. EKS manages the Kubernetes control plane. Teams still own workload configuration, access and appropriate compute choices.

- [ ] **Practical task** • Use the local Kubernetes commands below after checking context. Compare one Pod's labels, its readiness and the matching Service selector. Draw the path from load balancer to Service to ready Pod.

```bash
kubectl config current-context
# Continue only on a local practice cluster
kubectl get deploy,pods,svc,endpointslices -n default
kubectl get pods -n default --show-labels
kubectl get events -n default --sort-by=.metadata.creationTimestamp
```

**Incident practice** • A Pod is Running but receives no requests. Check readiness, selector labels, EndpointSlices, targetPort and the actual listener. Review network policy and ingress controller status after confirming endpoints.

## Interview 11

**Speak for one minute** • A Pod says Running but gets no traffic. Why?

<details>
<summary>Check your reasoning</summary>

Check readiness, selectors, EndpointSlices, target port and the listener.

</details>

### Day 11 questions and answers

<details>
<summary>1. Pod versus container?</summary>

A Pod groups containers sharing a network namespace and potentially volumes.

</details>

<details>
<summary>2. Why use a Deployment?</summary>

Maintain replicas and manage controlled rollouts.

</details>

<details>
<summary>3. Readiness versus liveness?</summary>

Readiness governs traffic eligibility. Liveness can trigger a restart.

</details>

<details>
<summary>4. Why use a startup probe?</summary>

Allow slow initialization before liveness and readiness checks take over.

</details>

<details>
<summary>5. Requests versus limits?</summary>

Requests inform scheduling. CPU limits can throttle and memory limit breaches can cause OOM termination.

</details>

<details>
<summary>6. What does Pending suggest?</summary>

Check scheduling events, resource requests, taints, storage and IP availability.

</details>

<details>
<summary>7. ImagePullBackOff?</summary>

Inspect registry path, credentials and network reachability.

</details>

<details>
<summary>8. CrashLoopBackOff?</summary>

Read previous logs and termination reason before changing probes.

</details>

<details>
<summary>9. How should a Pod access S3?</summary>

Assign a scoped workload identity such as EKS Pod Identity or IRSA.

</details>

<details>
<summary>10. Why monitor subnet headroom?</summary>

Common EKS VPC CNI setups consume VPC addresses for Pods and can exhaust subnet capacity.

</details>

<details>
<summary>11. Why does a Service have no ready endpoints?</summary>

Check selector labels, readiness conditions, namespace and endpoint publication.

</details>

<details>
<summary>12. What is a namespace?</summary>

A scope for many Kubernetes resources. Add RBAC and network controls for isolation.

</details>

<details>
<summary>13. Deployment versus StatefulSet?</summary>

Use StatefulSet when stable identity, ordered changes or per-replica storage matter.

</details>

<details>
<summary>14. What is a DaemonSet?</summary>

A controller that schedules a Pod on each eligible node.

</details>

<details>
<summary>15. Why use a Job?</summary>

It runs work to completion instead of maintaining a continuously running service.

</details>

<details>
<summary>16. What is a PVC?</summary>

A request for persistent storage, often provisioned through a StorageClass.

</details>

<details>
<summary>17. What does HPA scale?</summary>

Replica count based on configured metrics. Node capacity is a separate concern.

</details>

<details>
<summary>18. Why might a rollout stall?</summary>

Insufficient resources, failing probes, pull failures or scheduling constraints.

</details>

<details>
<summary>19. What does a PDB control?</summary>

It limits certain voluntary disruptions. It cannot prevent all outages.

</details>

<details>
<summary>20. How do you roll back safely?</summary>

Verify compatible data and configuration, restore the previous intended revision and monitor readiness.

</details>

**Finish Day 11** • Save the namespace, matching labels and ready endpoint count before cleanup. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 12](#day-12)

---

## Day 12

### Monitoring and SRE

**Goal** • Identify a failing business request and calculate an error budget.

**Keep as evidence** • Record the failing route and remaining budget after 40 of 100 allowed failures.

[Original lesson](DAY-12-MONITORING.md) · [Interview questions](#interview-12) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
U[User request] --> A[API]
A --> L[Logs]
A --> T[Traces]
A --> M[Metrics]
M --> P[Alert]
T --> D[Dependency timing]
```

CloudWatch collects metrics and logs and evaluates alarms. CloudTrail records supported API activity. Prometheus stores time-series metrics. Grafana visualizes data from sources. Track traffic, error rate, latency and saturation alongside deployment markers. Avoid using request IDs as metric labels. Keep them in logs or traces.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Observe a user-visible failure

```bash
python3 07-AWS/cloud-drill.py
```

Record the root status and issue status for each version. Explain which signal a simple port check misses.

### 2. Compute error budget remaining

```bash
python3 - <<'PY'
total=100000
allowed=total//1000
for errors in (40,100,130):
    print(errors, "failures:", allowed-errors, "remaining")
PY
```

A negative remaining budget means the objective has been exceeded. These examples use a 99.9 percent objective for a fixed request count.

### 3. Inspect real monitoring only if authorized

```bash
aws --profile lab-readonly --region ap-south-1 sts get-caller-identity
aws --profile lab-readonly --region ap-south-1 cloudwatch describe-alarms --state-value ALARM --query 'MetricAlarms[].AlarmName'
```

Optional sandbox checks. No alarms in ALARM does not establish that you have coverage. Verify metric dimensions, recent samples and notification routing.

## Production troubleshooting

**Dashboards appear green during an outage** · Check scope, data freshness, missing data rules and whether the probe exercises a real business operation.

**Alert storm after a dependency fails** · Group related symptoms, establish the earliest failing dependency and retain the customer impact signal.

## Applied scenario

Use CloudWatch for AWS metrics and logs, CloudTrail for recorded API activity, Prometheus for time-series metrics and Grafana for visualization. Use traces for latency across dependencies. Correlate with revision and timestamp.

- [ ] **Practical task** • Run `python3 07-AWS/cloud-drill.py`. Compare the root endpoint and issue lookup during v2. Write one synthetic check for issue content and one alert for elevated error ratio with a minimum request count.



**Incident practice** • CPU is low but users report slowness. Compare p95 latency by route and dependency. Check database connection waits, DNS, downstream calls and queue age. Verify the same customer operation after mitigation.

## Interview 12

**Speak for one minute** • Which alert would have caught this before a customer called?

<details>
<summary>Check your reasoning</summary>

Alert on a meaningful transaction and error rate. Explain how you would avoid low-volume noise.

</details>

### Day 12 questions and answers

<details>
<summary>1. What are the four golden signals?</summary>

Latency, traffic, errors and saturation.

</details>

<details>
<summary>2. Why use p95?</summary>

It reveals slow requests hidden by averages. Five percent can be slower still.

</details>

<details>
<summary>3. SLI versus SLO?</summary>

An SLI is a measured indicator. An SLO is the target over a window.

</details>

<details>
<summary>4. How many failures at 99.9% across 100,000 requests?</summary>

100 failures consume the full error budget.

</details>

<details>
<summary>5. CloudTrail versus CloudWatch?</summary>

CloudTrail helps identify recorded API activity. CloudWatch observes workload and service signals.

</details>

<details>
<summary>6. Why is an S3 read absent from event history?</summary>

Object-level access requires data-event logging. Management-event history is insufficient.

</details>

<details>
<summary>7. Why avoid request IDs as metric labels?</summary>

Unbounded unique values create excessive series. Put IDs in logs and traces.

</details>

<details>
<summary>8. How does a synthetic check help?</summary>

It validates user-visible behavior even when host monitoring is green.

</details>

<details>
<summary>9. What deserves a page?</summary>

An actionable urgent impact or a credible rapid threat to the service objective.

</details>

<details>
<summary>10. What belongs in a postmortem?</summary>

Impact, timeline, contributing factors, recovery, prevention owners and dates.

</details>

<details>
<summary>11. What is an error budget?</summary>

The failure allowance implied by the SLO over a window.

</details>

<details>
<summary>12. What does burn rate mean?</summary>

How quickly the budget is being consumed relative to its sustainable rate.

</details>

<details>
<summary>13. Counter versus gauge?</summary>

A counter accumulates events subject to resets. A gauge represents a current value.

</details>

<details>
<summary>14. How should you handle missing metrics?</summary>

Distinguish missing telemetry from zero activity using heartbeat and collection health.

</details>

<details>
<summary>15. What does tracing add?</summary>

It shows how request time is distributed across spans and dependencies.

</details>

<details>
<summary>16. Why correlate releases with alerts?</summary>

It narrows the investigation window while still requiring evidence of causation.

</details>

<details>
<summary>17. When should you suppress an alert?</summary>

During a known condition with an owner, expiry and alternative impact visibility.

</details>

<details>
<summary>18. How do logs become expensive?</summary>

High ingestion volume, long retention and repeated broad queries.

</details>

<details>
<summary>19. How do you verify recovery?</summary>

Repeat the failed transaction and confirm error rate and latency remain stable.

</details>

<details>
<summary>20. What is the first incident update?</summary>

State impact, start time, evidence, current mitigation and next update time.

</details>

**Finish Day 12** • Record the failing route and remaining budget after 40 of 100 allowed failures. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 13](#day-13)

---

## Day 13

### Security and disaster recovery

**Goal** • Measure data loss and service recovery separately.

**Keep as evidence** • Record the 18-minute loss, 35-minute recovery and byte comparison.

[Original lesson](DAY-13-SECURITY-DR.md) · [Interview questions](#interview-13) · [Course map](#course-map)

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

## Interview 13

**Speak for one minute** • Which target failed if the RPO is 15 minutes and RTO is one hour?

<details>
<summary>Check your reasoning</summary>

The recovery point missed by three minutes. Service recovery was within the hour. Improve recoverable data frequency.

</details>

### Day 13 questions and answers

<details>
<summary>1. How should humans access AWS?</summary>

Prefer federation, temporary sessions and MFA.

</details>

<details>
<summary>2. How do you respond to a leaked key?</summary>

Contain it immediately, investigate activity and sessions, restore access safely and clean up exposed copies.

</details>

<details>
<summary>3. Why can a secret read fail after rotation?</summary>

The application may cache credentials or lack permission on the new key or secret version.

</details>

<details>
<summary>4. Why use KMS?</summary>

Control encryption key usage and authorization. Check key policy as well as identity access.

</details>

<details>
<summary>5. What does WAF inspect?</summary>

Supported web requests. It does not replace network or identity controls.

</details>

<details>
<summary>6. RPO versus RTO?</summary>

RPO limits tolerable data loss in time. RTO limits recovery duration.

</details>

<details>
<summary>7. Failure 10:00, restore 10:35, last record 09:42?</summary>

35 minutes to restore and 18 minutes of data loss.

</details>

<details>
<summary>8. Does that meet 60-minute RTO and 15-minute RPO?</summary>

Recovery time meets target. Data loss exceeds target by three minutes.

</details>

<details>
<summary>9. Why test restores?</summary>

A backup can be unreadable, incomplete, too slow or missing required keys.

</details>

<details>
<summary>10. Why isolate backup access?</summary>

Reduce the chance that the same compromised identity can damage both production and recovery copies.

</details>

<details>
<summary>11. What is least privilege?</summary>

Grant only the actions and resources required under appropriate conditions.

</details>

<details>
<summary>12. Why separate backup accounts?</summary>

A compromised workload should have limited ability to damage recovery points.

</details>

<details>
<summary>13. Why might a restore fail despite a valid snapshot?</summary>

Missing key access, capacity, incompatible settings or network dependencies.

</details>

<details>
<summary>14. How do you test a recovery plan safely?</summary>

Restore into isolated infrastructure and disable outbound side effects.

</details>

<details>
<summary>15. Warm standby versus pilot light?</summary>

Warm standby runs a reduced functional stack. Pilot light keeps essential components ready for expansion.

</details>

<details>
<summary>16. What does immutability protect?</summary>

Configured retention can prevent alteration or deletion during its protected period.

</details>

<details>
<summary>17. How do you investigate a security group change?</summary>

Review management events, affected resources, principal and approved change record.

</details>

<details>
<summary>18. What does GuardDuty provide?</summary>

Threat findings requiring investigation and response.

</details>

<details>
<summary>19. Why preserve incident evidence?</summary>

It supports timeline reconstruction, containment decisions and follow-up.

</details>

<details>
<summary>20. Who approves disaster failback?</summary>

The designated recovery owner under the runbook after consistency and stability checks.

</details>

**Finish Day 13** • Record the 18-minute loss, 35-minute recovery and byte comparison. [Update your practice log](AWS-PRACTICE-LOG.md) · [Continue to Day 14](#day-14)

---

## Day 14

### System design

**Goal** • Design an API that survives a zone failure at peak traffic.

**Keep as evidence** • Draw the request and release paths, calculate capacity and describe rollback.

[Original lesson](DAY-14-SYSTEM-DESIGN.md) · [Interview questions](#interview-14) · [Course map](#course-map)

## Architecture and operating principles

```mermaid
flowchart TD
U[Client] --> A[ALB]
A --> X[API zone A]
A --> Y[API zone B]
X --> R[RDS]
Y --> R
X --> Q[SQS]
Y --> Q
Q --> W[Export worker]
W --> S[S3]
```

API Gateway handles HTTP entry, routing and authorization. Lambda runs code in response to events. Every concurrent execution consumes capacity. Size timeouts and retries around downstream limits. Reused execution environments can cache clients, but durable state belongs in external storage.

SQS buffers requests for the export worker. Store a stable job ID and acknowledge a message only after durable completion. Retry transient faults with backoff and move repeated failures to a dead-letter queue. Use SNS to fan out completion notifications when multiple consumers need the result.

Use Cost Explorer to group spend by service, Region and usage type. Add owner and environment tags, budgets and anomaly notifications. Compare on-demand flexibility, commitments for predictable baseline usage and Spot for interruption-tolerant work. A budget alert is not a hard spending ceiling.

Site-to-Site VPN provides encrypted tunnels over IP. Direct Connect provides dedicated connectivity. Design encryption separately where required. Transit Gateway connects multiple networks through routing domains. Route 53 Resolver endpoints and forwarding rules support hybrid DNS. Organizations groups accounts and applies guardrails.

Compare a managed model API such as Bedrock, managed hosting through SageMaker and self-managed GPU nodes on EC2 or EKS. Decide based on model availability, data requirements, throughput, latency, operational effort and cost.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Size for one-zone failure

```bash
python3 - <<'PY'
from math import ceil
for utilization in (1.0,0.7):
    per_zone=ceil(200/(75*utilization))
    print(per_zone, "per zone", 2*per_zone, "total")
PY
```

At full measured throughput the minimum is six total. Targeting 70 percent capacity under failure raises it to eight. Verify the database can meet demand.

### 2. Estimate queue recovery

```bash
python3 - <<'PY'
for workers in (20,30,50):
    net=workers-30
    print("throughput",workers,"drain seconds",12000/net if net>0 else "no recovery")
PY
```

Here the variable workers represents aggregate completions per second. With 30 arrivals per second only the 50-per-second case drains the backlog, in 600 seconds.

### 3. Present the failure and recovery

```bash
python3 07-AWS/cloud-drill.py
```

Give a three-minute explanation covering request flow, the injected failure, evidence of recovery, residual risks and the next validation step.

## Production troubleshooting

**A zone fails during deployment** · Pause promotion, check remaining capacity, restore healthy replicas and verify the database endpoint before resuming.

**Duplicate export requests create duplicate charges** · Use an idempotency key and atomic result storage. Acknowledge work after durable completion and test duplicate delivery.

## Applied scenario

Start with users, traffic, peak load, latency, availability, data retention, cost and recovery requirements. Choose the simplest architecture meeting them. Describe request flow, release flow and failure recovery separately.

- [ ] **Practical task** • Use the [eight design examples](AWS-SYSTEM-DESIGN.md). Draw an issue API for 200 requests per second, with each task tested at 75 requests per second. Require survival of one AZ failure across two zones. Include a database, report storage and monitoring.



**Incident practice** • A zone fails during a rollout. Pause the rollout, measure remaining healthy capacity and dependency health, then restore service while preserving rollback options. Check synthetic requests and update the incident timeline.

## Interview 14

**Speak for one minute** • Why would you choose eight tasks when six can handle the load?

<details>
<summary>Check your reasoning</summary>

Four per zone keep the surviving zone below the 70 percent target at the stated load. Explain the added cost.

</details>

### Day 14 questions and answers

<details>
<summary>1. What is the bare minimum task count in the exercise?</summary>

Three per AZ, six total, leaves 225 requests per second after losing one AZ. Add operational headroom.

</details>

<details>
<summary>2. How do you protect the DB?</summary>

Private subnets, limited app access, encryption, monitored connections and tested recovery.

</details>

<details>
<summary>3. Where do uploaded files go?</summary>

S3 for durable objects. Store metadata and ownership in the database.

</details>

<details>
<summary>4. How do you process long-running exports?</summary>

Queue work, return a job ID and let idempotent workers store results.

</details>

<details>
<summary>5. Why use a dead-letter queue?</summary>

Isolate repeatedly failing work for inspection before controlled retries.

</details>

<details>
<summary>6. What belongs in a cache?</summary>

Frequently read data with a clear expiry and invalidation policy. Avoid leaking private responses.

</details>

<details>
<summary>7. How would you cut costs?</summary>

Measure by service and workload, rightsize, review retention and transfer charges, then validate reliability.

</details>

<details>
<summary>8. How do you connect an office?</summary>

Plan nonoverlapping networks, redundant VPN or Direct Connect, routing and private DNS.

</details>

<details>
<summary>9. What changes for an AI feature?</summary>

Separate inference capacity, enforce request limits and monitor queue delay, GPU memory, latency and cost.

</details>

<details>
<summary>10. How do you demonstrate readiness?</summary>

Show a reproducible lab, diagram, rollback evidence and recovery test. Label simulated results accurately.

</details>

<details>
<summary>11. How do you start a design interview?</summary>

Clarify traffic, latency, critical data, budget and failure targets before choosing products.

</details>

<details>
<summary>12. Why keep API replicas stateless?</summary>

Any healthy replica can accept a request and replacements need less recovery work.

</details>

<details>
<summary>13. Why limit concurrent requests?</summary>

Prevent saturation of downstream pools and bound resource use.

</details>

<details>
<summary>14. How do you handle duplicate submissions?</summary>

Use idempotency keys and atomic durable recording of outcomes.

</details>

<details>
<summary>15. When is a second Region justified?</summary>

When recovery, latency or residency requirements warrant the added replication and operational burden.

</details>

<details>
<summary>16. How do you estimate queue recovery?</summary>

Divide backlog by successful processing rate minus incoming rate when that difference is positive.

</details>

<details>
<summary>17. What makes an architecture observable?</summary>

User-facing indicators, dependency telemetry, deployment history and actionable alerts.

</details>

<details>
<summary>18. How should retries behave?</summary>

Bound retries, use backoff and jitter and ensure repeated operations are safe.

</details>

<details>
<summary>19. When avoid Kubernetes?</summary>

When a simpler managed runtime meets requirements and operational overhead is unjustified.

</details>

<details>
<summary>20. How do you close the interview?</summary>

Summarize trade-offs, remaining risks, failure recovery and what you would measure first.

</details>

**Finish Day 14** • Draw the request and release paths, calculate capacity and describe rollback. [Update your practice log](AWS-PRACTICE-LOG.md) · [Review the course](#course-map)
