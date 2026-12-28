# AWS IAM for DevOps engineers

[Cloud study guide](CLOUD-DEVOPS-STUDY-GUIDE.md) · [Runnable Floci lab](floci-iam-lab.sh) · [Production troubleshooting](#production-troubleshooting) · [20 interview questions](#20-interview-questions)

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

## 20 interview questions

Try answering each question aloud first. Then use the example to explain how you would check your answer on a real system.

### 1. What is IAM?

AWS Identity and Access Management (IAM) controls who can do what in an AWS account. I break a request into four parts: the principal, action, resource and conditions.

For example, a session of the ReportReader role requests `s3:GetObject` on `arn:aws:s3:::example-bucket/reports/101.txt`. A production policy could also require the request to come through a particular VPC endpoint. When debugging, I write down those four details before changing permissions.

### 2. Authentication versus authorization?

Authentication establishes who made the request. Authorization checks whether that identity can perform the requested operation. A valid identity can have very limited access.

In the lab, `floci sts get-caller-identity --query Arn` shows the identity signing the request. Even if it succeeds, listing the bucket may return AccessDenied. I check for `s3:ListBucket` on the bucket before changing any credentials. GetCallerIdentity itself requires no permission grant.

### 3. What is the account root user?

The root user is the account’s original identity. It has extensive authority, including some account operations that an IAM administrator cannot perform. It is separate from the Linux root user on an EC2 instance.

I protect root sign-in with MFA, secure the recovery email and phone, avoid root access keys and monitor root use. For everyday administration I use federated access with an appropriate role. A request to deploy an application is no reason to sign in as root.

### 4. User versus role?

An IAM user is a persistent identity that can have a password or long-lived access keys. A role is a persistent set of trust and permission rules. Each session obtained by assuming it has temporary credentials.

For people, I prefer federation through IAM Identity Center. For an EC2 application, I attach a role through an instance profile. Replacing the instance then requires no manual key distribution.

### 5. Can an IAM group assume a role?

No. A group distributes identity policies to IAM users. It has no credentials, cannot sign requests and cannot be the principal in a role trust policy. Groups can contain users only.

In our lab, the Analysts group grants its members permission to request `sts:AssumeRole` on ReportReader. ReaderLab signs the request, and the role trusts ReaderLab. The resulting session ARN identifies the role and session name.

### 6. What does STS return?

AWS Security Token Service (STS) returns a temporary access key ID, secret access key, session token and expiration time from AssumeRole. The response also identifies the assumed role session. The caller must use the returned credentials to act as the role.

The lab requests 900 seconds, or 15 minutes. Check the caller ARN before and after switching. Look for `assumed-role/ReportReader/practice`. A supported SDK role provider can refresh credentials automatically. Manually exported values expire and need replacement. Never print credentials to CI logs.

### 7. What is least privilege?

Least privilege means granting the smallest set of actions, resources and conditions needed to complete a task. I start with the application’s actual API calls, then test the limits of the policy.

For a report reader that already knows the key, I allow `s3:GetObject` on `reports/*`. I verify the downloaded bytes, then try a private object, a write and a listing. A network error proves nothing about permissions. Each prohibited call should specifically return AccessDenied.

### 8. Trust policy versus permissions policy?

A role’s trust policy controls which principals may assume it and under what conditions. Its permissions policies specify what the role session can do, subject to other applicable policies.

I first identify which call failed. If STS rejects AssumeRole, I inspect the caller, trust relationship and any required conditions. If STS succeeds but S3 rejects GetObject, I inspect the session ARN, object ARN, role and bucket policies, and any applicable KMS key permissions.

```mermaid
flowchart TD
  A["ReaderLab requests ReportReader"] --> B{"STS allows AssumeRole?"}
  B -->|No| C["Check caller and trust conditions"]
  B -->|Yes| D["Use temporary credentials"]
  D --> E{"S3 allows GetObject?"}
  E -->|No| F["Check object path and effective permissions"]
  E -->|Yes| G["Verify report content"]
```

### 9. Implicit versus explicit deny?

An implicit deny means no applicable grant authorizes the request. An explicit deny is a matching Deny statement that overrides applicable allows.

In the lab, reading `private/101.txt` fails because the read grant covers only `reports/*`. Uploading fails because the role explicitly denies PutObject. Adding an upload Allow leaves that denial in force. To change the outcome, review the matching Deny and its scope with the policy owner.

### 10. Managed versus inline policy?

Managed policies are independent policies that multiple users, groups or roles can share. AWS maintains AWS-managed policies. Your team controls customer-managed policies and can switch between retained versions. An inline policy belongs to one identity and is deleted with it.

For a shared report-reading policy I prefer a customer-managed policy reviewed in Git. Before changing it, I check which roles use it because a new default version can affect every attachment. For a single disposable lab role, an inline policy is convenient.

### 11. What is a permissions boundary?

A permissions boundary is a managed policy that limits what identity-based policies can grant to an IAM user or role. It grants nothing on its own.

Suppose a developer creates a role whose identity policy allows S3 reads and writes. If its boundary allows only reads, that identity policy can grant only reads. I also review resource policies, because a direct grant to a session ARN can follow different evaluation rules.

### 12. What is an SCP?

A service control policy (SCP) is an AWS Organizations policy that limits available permissions for affected principals in member accounts. It does not grant permissions. A matching SCP deny overrides AdministratorAccess in a member account.

If a deployment works in one account but fails in another, I inspect policies inherited from the organization root, organizational units and account. For example, a Region restriction may block EC2 creation. SCPs do not restrict the management account or service-linked roles.

### 13. How does cross-account access work?

For cross-account AssumeRole, the source identity needs permission to call `sts:AssumeRole` on the destination role ARN. The destination role must trust the source principal. Any trust conditions must also be met.

For example, a build role in account A assumes DeployRole in account B. I verify that GetCallerIdentity now shows account B and the expected session. If deployment then fails, I inspect the destination role’s permissions for the failed service action. The original build permissions do not carry over into the role session.

### 14. What is iam:PassRole?

`iam:PassRole` authorizes a caller to supply a role to an AWS service during an operation. The service later assumes that role. The caller does not receive the role’s temporary credentials.

For example, a pipeline creating a Lambda function needs the relevant Lambda permission and PassRole on the approved execution role in the same account. I restrict the role ARN and use `iam:PassedToService` with `lambda.amazonaws.com`. The execution role must also trust Lambda. To audit this, inspect the CreateFunction event because PassRole is a permission check inside that operation.

### 15. Why can I download an object but not list its bucket?

S3 evaluates downloading and listing separately. Downloading a known key uses `s3:GetObject` on an object ARN. Listing keys uses `s3:ListBucket` on the bucket ARN.

| Operation | IAM action | Example resource |
|---|---|---|
| Read a report | `s3:GetObject` | `arn:aws:s3:::example-bucket/reports/*` |
| Discover keys | `s3:ListBucket` | `arn:aws:s3:::example-bucket` |

If the app must discover reports, I add a limited listing grant using an `s3:prefix` condition for the requested reports prefix. If it already knows the key, a failed listing can be the correct result.

### 16. How should EC2 read S3?

I attach an instance profile containing a role that trusts EC2. I grant the role access to the necessary S3 objects. The SDK’s default credential chain can retrieve temporary credentials through the instance metadata service and refresh them.

I require IMDSv2 and check the caller ARN from the application environment. If it shows an unexpected user, I look for environment credentials overriding the role. For a timeout, I check DNS and the network path to S3. For a 403, I check the policy and object key.

### 17. How do you connect GitHub Actions to AWS?

I configure GitHub as an OpenID Connect (OIDC) provider in AWS. The workflow requests an identity token and exchanges it through STS AssumeRoleWithWebIdentity for short-lived deployment credentials.

For a main-branch workflow using the standard GitHub subject format, I restrict the trust policy’s audience to `sts.amazonaws.com` and subject to `repo:mahendranathdev/git-devops-lab:ref:refs/heads/main`. An environment-based job uses a different subject, such as `repo:mahendranathdev/git-devops-lab:environment:production`. I protect that environment and verify the actual subject format.

The job needs `id-token: write` to request its token. AWS permissions come from the role. Before deployment, I verify the expected account and role ARN.

### 18. Which ECS role handles a failed image pull?

For a Fargate task pulling a private ECR image, I check the task execution role. ECS uses it for startup operations such as pulling images and sending configured logs. The task role provides credentials to the running application.

I read the stopped reason first. For an authorization error, I check the execution role and ECR repository policy. For a timeout, I check DNS, outbound HTTPS and routes to ECR and S3. For a missing image, I verify the repository, Region and image tag or digest.

### 19. What do you do after an access key leak?

I treat an exposed key as compromised, even if the Git commit disappears. My first priority is to contain access and preserve evidence.

1. Notify the incident owner, identify the key’s principal and deactivate the exposed long-lived key promptly. Coordinate a safe workload cutover.
2. Review CloudTrail across relevant Regions and accounts for use of the key, role assumptions, new credentials and infrastructure changes. Check relevant data events where available.
3. Investigate temporary sessions separately. Disabling the original access key may leave issued sessions usable. Revoke affected sessions where supported and assess the impact on other workloads.
4. Restore service using a scoped role where possible. Verify the application and remove the retired key.
5. Remove exposed copies from Git history, CI logs and artifacts through a coordinated cleanup. Enable secret scanning and document the timeline.

### 20. How do you prove an IAM change is safe?

I define what must work and what must remain blocked before changing the policy. I review the diff, validate it with IAM Access Analyzer and test under the actual intended identity in a sandbox. Validation alone cannot prove runtime behavior.

For ReportReader, I expect one successful download and three denials. I record the caller ARN and results, deploy to a limited set of workloads, monitor access errors and keep the previous policy ready for rollback.

**Practice from the repository root**

```bash
bash 07-AWS/floci-iam-lab.sh
```

The script starts a disposable Floci container on port 14566 and checks policy enforcement. If it cannot confirm enforcement, investigate the emulator setup before interpreting the test. Repeat critical checks in an authorized AWS sandbox before a production rollout.

## References and further practice

- [STS AssumeRole CLI](https://docs.aws.amazon.com/cli/latest/reference/sts/assume-role.html)
- [Passing roles to services](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_use_passrole.html)
- [IAM Access Analyzer policy validation](https://docs.aws.amazon.com/IAM/latest/UserGuide/access-analyzer-policy-validation.html)
- [Floci IAM and enforcement](https://floci.io/floci/services/iam/) and [STS](https://floci.io/floci/services/sts/)
- [AWS IAM security practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)
- [Policy evaluation rules](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic_policy-eval-denyallow.html)
- [Troubleshoot AccessDenied](https://docs.aws.amazon.com/IAM/latest/UserGuide/troubleshoot_access-denied.html)
- [ECS IAM roles](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs-iam-role-overview.html)
- [GitHub Actions OIDC for AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)
- [CloudTrail event history](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/view-cloudtrail-events.html)

**Next exercise** • Draw how a private EC2 instance reaches S3 through a gateway endpoint. Mark the role policy, endpoint policy, route table and bucket policy. Which problem would produce a timeout and which would produce a signed 403?
