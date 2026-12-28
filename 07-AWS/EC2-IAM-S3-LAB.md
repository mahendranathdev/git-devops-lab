# EC2 identity and S3 AccessDenied

28 December 2026 | Amazon Linux 2023 | AWS CLI | Practical notes

**Result** The AWS CLI used the EC2 role successfully. S3 denied the request to list buckets. The reason remains open. The learner reported stopping the instance after the test.

## 1. From the IAM console to a Linux shell

The session included a local Floci console and a real AWS account. The following checks ran on the AWS instance. A bucket created in the emulator belongs to a separate environment.

**Identify the caller.** The IAM user had AmazonS3ExpressReadOnlyAccess through a group and a custom policy directly attached. The custom policy name alone cannot establish its permissions. Neither attachment tells us what the EC2 role can do.

**Find or launch one lab server.** EC2 showed zero instances in the selected view. Check the region and filters before launching. The lab used Amazon Linux 2023, a micro instance and a key pair. Check costs before repeating the launch. Inbound HTTPS was selected during setup but is unnecessary for outgoing S3 requests. For direct SSH, restrict port 22 to your IP.

**Attach the role.** In IAM > Roles, inspect Permissions and Trust relationships. EC2 needs trust for ec2.amazonaws.com. In EC2 > Instances, select the lab server, then Actions > Security > Modify IAM role. Choose the intended instance profile and update. Review any current role before replacing it.

**Connect.** The role appeared under Security. Connect > EC2 Instance Connect opened a shell as ec2-user. The typo `las` produced command not found. The corrected `ls` returned no visible entries in the local directory.

## 2. Follow the request

```mermaid
flowchart TD
  A[EC2 instance profile] --> B[Temporary role credentials]
  B --> C[AWS CLI on Amazon Linux]
  C --> D[STS identity confirmed]
  C --> E[S3 bucket listing denied]
```

## 3. Evidence from the terminal

Run these inside the EC2 shell. The ARN below is a sanitized example. No static keys or aws configure step are needed.

```bash
aws sts get-caller-identity
```

```text
arn:aws:sts::<account>:assumed-role/<lab-role>/<instance-id>
```

The assumed-role segment identified the session. The role name matched the role selected on EC2. This establishes which identity made the call. Each S3 operation has its own permission check.

```bash
aws s3 ls
```

**Observed** AccessDenied was reported. The full error was not captured. Listing general purpose buckets across the account requires s3:ListAllMyBuckets. Access to a specific object remains untested.

## 4. Resume without broadening access

1. With the instance stopped, inspect IAM > Roles > the attached role > Permissions. Review managed and inline policies, resource scope, conditions and any permissions boundary. Leave the user's policies alone.
2. Decide whether the application needs account-wide discovery. For a known lab bucket, test only the operation required. Replace both example values below before running on the restarted lab server.

```bash
bucket='your-lab-bucket'
key='lab/example.txt'
aws sts get-caller-identity
aws s3 ls "s3://$bucket/lab/"
aws s3api head-object --bucket "$bucket" --key "$key"
```

3. Listing a prefix needs s3:ListBucket on the bucket. A normal HeadObject on a current object needs s3:GetObject on the object. Use a known existing key. A missing key can also yield 403 when list access is absent.
4. If denied, record the action, resource and exact redacted error. Check applicable explicit denies, organization controls and endpoint policies. For a bucket request, check its policy too. Request only the needed scope, then retry the same operation. No fix was verified in this session.

**Pause the lab.** Choose Instance state > Stop instance. Leave Skip OS shutdown unchecked and verify Stopped. Compute usage pauses, but EBS storage may still cost money. Restart only for a live test.

## 5. Interview practice | Identity

**1. What did the successful STS call prove?** It identified the caller as a session of the intended role.

**2. What is an instance profile?** It is the container AWS uses to associate an IAM role with EC2.

**3. What does a trust policy control?** It identifies who may assume the role and under what conditions.

**4. What does a permissions policy control?** It describes allowed or denied actions, resources and conditions.

**5. Why avoid long-lived keys here?** EC2 supplies temporary role credentials and refreshes them automatically.

**6. Does ec2-user identify the AWS principal?** It identifies the Linux login. STS identifies the AWS caller.

**7. Does group membership transfer to EC2?** User group permissions apply to the user. The instance uses its role session.

**8. Why check the region first?** The EC2 list is regional. An empty view could lead to a duplicate launch.

**9. Why did ls show no buckets?** It reads the local filesystem. The AWS CLI sends requests to S3.

**10. How do I detect a different CLI identity?** Compare the STS ARN with the expected role. Check profile and environment overrides privately if they differ.

## 6. Interview practice | Troubleshooting

**11. Why can STS succeed while S3 fails?** Identifying a caller and authorizing a bucket list are separate decisions.

**12. Which action lists account buckets?** s3:ListAllMyBuckets authorizes ListBuckets.

**13. Which action lists keys in a bucket?** s3:ListBucket applies to the bucket ARN.

**14. Can one key be readable without bucket discovery?** Yes. An object grant can allow s3:GetObject independently.

**15. Why avoid granting full S3 access?** A read test does not need permission to overwrite or delete data.

**16. Can another allow override an explicit deny?** No. Find the applicable deny and review its purpose.

**17. Does port 443 need to be open inbound?** An outgoing HTTPS call to S3 needs outbound connectivity. It does not require hosting an HTTPS server.

**18. Why keep the complete error?** It may identify the denied action and policy type, narrowing the investigation.

**19. Why use a normal stop?** It gives Linux time to flush writes and shut services down cleanly.

**20. How would you explain this incident?** I verified the EC2 role with STS, isolated the failure to bucket discovery and planned a narrower test against a known object. The cause is still unconfirmed.

## AWS references

- [Attach an EC2 role](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/attach-iam-role.html)
- [ListBuckets](https://docs.aws.amazon.com/AmazonS3/latest/API/API_ListBuckets.html)
- [HeadObject](https://docs.aws.amazon.com/AmazonS3/latest/API/API_HeadObject.html)
- [Instance lifecycle](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html)
