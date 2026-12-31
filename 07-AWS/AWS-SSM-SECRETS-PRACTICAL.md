# 6 · Systems Manager and Secrets Manager

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Separate non-sensitive application settings from credentials. Read a parameter and inspect secret metadata without printing a secret.

```mermaid
flowchart TD
 A[Application role] -->|GetParameter| P[Parameter Store]
 A -->|GetSecretValue in real application| S[Secrets Manager]
 S --> K[KMS]
 P -->|SecureString only| K
```

## Decide where values belong

Use a String parameter for a non-secret environment name. SecureString encrypts parameter values through KMS. Secrets Manager supports secret versions and rotation workflows for credentials. Avoid putting sensitive data in resource names, descriptions, tags, user data, shell arguments or Git.

## Console exercise

Review Parameter Store tier, API throughput, KMS, secret storage, requests and rotation costs. Skip the Secrets Manager creation step to avoid provisioning a billable secret. If you lack a sandbox, practice the access matrix below.

1. Systems Manager → Parameter Store → Create parameter. Set /practice/web/environment, Standard tier, String and value staging. Inspect its version. Edit only this lab parameter to staging-v2. Compare History to the current value.
2. With the approved [CLI profile](AWS-CLI-PRACTICAL.md), query only this non-sensitive setting.

```bash
aws ssm get-parameter --region ap-south-1 --name /practice/web/environment \
  --query 'Parameter.{Name:Name,Value:Value,Version:Version}'
```

3. Optional paid step: Secrets Manager → Store a new secret → Other type of secret. Use the key demo and an invented disposable value unrelated to real passwords. Choose the default service key, name practice/web/demo and leave rotation off. Inspect metadata only.

```bash
aws secretsmanager describe-secret --region ap-south-1 \
  --secret-id practice/web/demo --query '{Name:Name,Rotation:RotationEnabled}'
```

4. In Systems Manager → Fleet Manager, inspect an existing authorized lab managed node if present. Session Manager can provide shell access without inbound SSH. Check the SSM Agent, instance profile, client permissions and outbound access to Systems Manager endpoints over HTTPS. Do not open SSH to fix an offline agent. If permitted, select the disposable node → Start session, run `hostname` and `id`, then exit. Skip if no node is enrolled.

## Offline access review

| Actor | Intended permission | Must avoid |
|---|---|---|
| Auditor | DescribeSecret on one demo secret | GetSecretValue |
| App | GetParameter on the environment path and GetSecretValue on its own secret | Broad write or list access |
| Deployer | PutParameter on the intended deployment path | Unrelated production changes |

**Pass:** The setting shows staging-v2 and an incremented version. The metadata response contains no secret value. A successful DescribeSecret call alone does not prove GetSecretValue is denied. Review effective policies with an administrator or authorized simulator.

**Troubleshoot:** ParameterNotFound suggests path, case, account or Region. AccessDenied may involve identity policy, KMS key policy, boundaries or an organization policy. Avoid granting administrator access as a shortcut.

**Cleanup:** Remove only the lab parameter. Schedule deletion of the synthetic secret using the normal recovery window and check the pending deletion date. Close any sessions. Do not force-delete secrets.

## Interview practice

1. **What is Parameter Store?** Hierarchical configuration storage.
2. **Which type protects values with KMS?** SecureString.
3. **What is Secrets Manager for?** Managing credentials and their lifecycle.
4. **What is rotation?** Replacing and coordinating a credential with its service.
5. **Does a metadata read expose the secret?** DescribeSecret omits the secret value.
6. **Why avoid secrets in names?** Metadata may be visible in logs.
7. **Why use paths?** To organize settings by environment and application.
8. **What tracks parameter changes?** Versions and history.
9. **What is a managed node?** A host registered with Systems Manager.
10. **What connects the host?** SSM Agent.
11. **Why use an instance profile?** To deliver role credentials to EC2.
12. **What is Session Manager?** Managed interactive access to enrolled nodes.
13. **Does it need inbound SSH?** No.
14. **Why use HTTPS endpoints?** The agent communicates outbound with AWS.
15. **What is Run Command?** Remote execution on managed nodes.
16. **What is a maintenance window?** A schedule for approved operational work.
17. **Why avoid plaintext CLI values?** History and process inspection can expose them.
18. **What protects a customer-managed key?** KMS policies and applicable IAM permissions.
19. **Why use a recovery window?** To recover from unintended deletion.
20. **What proves the lab?** Correct parameter version and metadata-only secret output.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-parameter-store.html) · [AWS guide 2](https://docs.aws.amazon.com/secretsmanager/latest/userguide/create_secret.html)

[Lab 5](AWS-CLOUDTRAIL-CONFIG-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 7](AWS-ECR-ECS-PRACTICAL.md)
