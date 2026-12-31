# 11 · DevOps project | Release and rollback

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Project:** Package a tiny web service, gate a release with a Jenkins smoke test, review a Terraform plan for ECR and demonstrate rollback. Split this into two Sunday sessions. The local path needs Git, Docker, curl and Bash. AWS deployment is optional. This is a guided project with a manual deployment approval, not a predeployed stack.

```mermaid
flowchart TD
 G[Git commit] --> J[Jenkins builds and tests]
 J -->|Pass| R[Approved ECR image]
 J -->|Fail| X[Stop release]
 T[Terraform plan] -->|Review and provision| R
 R --> E[ECS service]
 E --> C[CloudWatch verification]
 C -->|Failure| B[Previous task definition]
```

## Session 1 · Build and verify locally

Use the Dockerfile and index.html from [ECR and ECS](AWS-ECR-ECS-PRACTICAL.md). In a new project directory commit those files with this smoke.sh. Use a dedicated trusted Linux agent with Docker access. Do not grant untrusted pull requests access to the Docker socket. Use a reviewed, pinned base image before a production deployment.

```bash
#!/usr/bin/env bash
set -euo pipefail
image=${1:?Pass a local image tag}
expected=${2:?Pass the expected release marker}
cid=$(docker run --rm -d -p 127.0.0.1::8080 "$image")
trap 'docker stop "$cid" >/dev/null 2>&1 || true' EXIT
addr=$(docker port "$cid" 8080/tcp | head -n 1)
[[ "$addr" == 127.0.0.1:* ]]
body=$(curl --retry 6 --retry-connrefused --retry-delay 1 --max-time 5 -fsS "http://$addr/")
if [[ "$body" != "$expected" ]]; then
  echo 'Unexpected release marker' >&2
  exit 1
fi
echo "PASS $expected"
```

Use a Jenkins Pipeline from SCM with the following Jenkinsfile. Set the docker-lab label on a dedicated agent. Use a Multibranch Pipeline or Pipeline from SCM with a working Git checkout. No AWS keys are required.

```groovy
pipeline {
  agent { label 'docker-lab' }
  options { timeout(time: 10, unit: 'MINUTES') }
  stages {
    stage('Build') {
      steps {
        sh 'docker build -t practice-web:ci-$BUILD_NUMBER .'
      }
    }
    stage('Smoke') {
      steps {
        sh 'bash smoke.sh practice-web:ci-$BUILD_NUMBER release-v1'
      }
    }
  }
}
```

Run these checks locally before using Jenkins. The second check must fail because the expected marker deliberately differs. Confirm the failure message is Unexpected release marker, not a Docker or network error.

```bash
docker build -t practice-web:baseline .
bash smoke.sh practice-web:baseline release-v1
bash smoke.sh practice-web:baseline wrong-marker
```

Change index.html to release-v2 on a practice branch. The old Jenkins expectation should block the release. Update the expected marker in a reviewed commit and rerun. Keep the previous image. A test based on the exact marker detects the wrong artifact. Add application-specific tests before real deployment.

## Session 2 · Terraform and optional AWS handoff

In a new infra directory save main.tf below. Use the [CLI sandbox](AWS-CLI-PRACTICAL.md). Do not commit state, plans, credentials or .terraform. Review and commit the provider lock file. Use an unused repository name. Do not import an existing lab by accident.

```hcl
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
variable "sandbox_account" {
  type = string
}
provider "aws" {
  region              = "ap-south-1"
  allowed_account_ids = [var.sandbox_account]
}
resource "aws_ecr_repository" "web" {
  name                 = "practice-web-project"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = false
  tags                 = { Project = "web-practice" }
}
output "repository_url" {
  value = aws_ecr_repository.web.repository_url
}
```

```bash
terraform init
terraform fmt
terraform validate
read -rp 'Expected sandbox account: ' TF_VAR_sandbox_account
export TF_VAR_sandbox_account
terraform plan -out=review.tfplan
```

**Decision:** Expect exactly one repository addition and no replacements or deletions. Stop at plan to avoid provisioning. Terraform here owns only ECR. Compute, network and log resources below are managed separately. If approved and costs acceptable, apply the reviewed plan with `terraform apply review.tfplan`. Check the resulting URI.

### Optional live release and rollback

1. Use the ECR login pattern from lab 7 with the exact verified project registry. Its original URI guard accepts only practice-web, so use the following from the Terraform directory after a successful apply. Run this only for locally tested builds. Use distinct immutable tags for the two successful build numbers.

```bash
set -euo pipefail
REPO=$(terraform output -raw repository_url)
REGISTRY=${REPO%%/*}
[[ "$REGISTRY" == "$TF_VAR_sandbox_account.dkr.ecr.ap-south-1.amazonaws.com" ]]
read -rp 'Successful Jenkins build number on this Docker host: ' BUILD
[[ "$BUILD" =~ ^[0-9]+$ ]]
aws ecr get-login-password --region ap-south-1 |
  docker login --username AWS --password-stdin "$REGISTRY"
docker tag "practice-web:ci-$BUILD" "$REPO:ci-$BUILD"
docker push "$REPO:ci-$BUILD"
docker logout "$REGISTRY"
```

2. On the trusted host that holds the tested images, record each ECR digest. If Jenkins uses ephemeral agents, arrange an approved artifact handoff before publishing. Never rebuild a different image silently.
3. Follow the [Fargate task setup](AWS-ECR-ECS-PRACTICAL.md), substituting the project digest URI and matching release marker in each health check. Use a Linux x86-64 build for that task. Create two revisions of one task family. Start an ECS **service** at desired count one with revision 1, rolling updates and deployment circuit breaker with rollback. Use the same dedicated network restrictions. Allow for overlapping billable tasks during deployment.
4. Wait for a completed healthy deployment before updating the service to revision 2. Verify the task's image digest, container health, service events and GET logs. For a controlled rollback, update back to revision 1 and verify its original digest and healthy state. No client traffic is needed. Do not inject failures into shared infrastructure.
5. Record deployment and recovery duration. If an update fails, inspect the stopped reason, health command, IAM, image architecture and logs. A circuit breaker requires a previous completed deployment for automatic rollback.

## Cleanup and portfolio evidence

Scale only the lab service to zero, confirm no running tasks, delete the service and remove the lab ECS resources, logs and unused roles. Remove only the project's disposable images after the rollback test. A nonempty repository should block deletion. Review `terraform plan -destroy` for exactly the intended repository, then use interactive `terraform destroy` only in this dedicated state. Remove private saved plans and keep unrelated resources intact.

Submit a redacted README with architecture, local success, expected failure, release verification, rollback timings and costs. Clearly label steps skipped. Do not claim cloud deployment based on a local test.

## Interview practice

1. **What is CI?** Frequent automated build and test feedback.
2. **What is the release gate?** A required passing smoke check.
3. **Why bind loopback?** To keep the test endpoint local.
4. **Why random ports?** To avoid collisions between test jobs.
5. **Why use a trap?** To stop the temporary container even after failure.
6. **What does Jenkins archive as evidence here?** Its build log, unless additional artifacts are configured.
7. **What is an immutable release?** An artifact that is not overwritten.
8. **Why use digests?** To identify the exact tested image.
9. **Why preserve a prior release?** To enable rollback.
10. **What does Terraform own here?** One ECR repository.
11. **What is state?** The mapping between configuration and managed resources.
12. **Why protect plan files?** They can include sensitive values.
13. **Why restrict provider accounts?** To reduce wrong-account changes.
14. **What is a deployment circuit breaker?** A mechanism to fail a deployment that cannot stabilize.
15. **What is required for automatic rollback?** An earlier completed deployment.
16. **How do tasks differ from a service?** A service maintains desired capacity.
17. **What can make a good image fail?** Bad configuration, permissions or network access.
18. **What measures recovery?** Elapsed time to restored verified service.
19. **What proves rollback?** The old digest running healthy with matching evidence.
20. **Why verify cleanup separately?** Terraform does not own every resource in this lab.

## Further reading

[AWS guide 1](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/aws-build) · [AWS guide 2](https://www.jenkins.io/doc/book/pipeline/syntax/) · [AWS guide 3](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-circuit-breaker.html)

[Lab 10](AWS-COST-SECURITY-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md)
