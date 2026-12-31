# 7 · ECR and ECS on Fargate

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Build a small image, verify its response, publish to ECR and run one short-lived Fargate task. ECS schedules containers. ECR stores images. Fargate supplies compute.

```mermaid
flowchart TD
 B[Docker build] --> R[Private ECR]
 R -->|Image pull| T[ECS task on Fargate]
 E[Task execution role] --> T
 T --> L[CloudWatch Logs]
```

## Local practical

In an empty directory on a Linux Docker host, create a Dockerfile that serves a synthetic response as an unprivileged user. The architecture here matches a Linux x86-64 Fargate task. ARM laptops may need emulation or a matching ARM64 build and task.

```bash
mkdir -p web-lab && cd web-lab
printf 'release-v1\n' > index.html
cat > Dockerfile <<'EOF'
FROM python:3.12-alpine
WORKDIR /site
COPY index.html .
USER 65534:65534
EXPOSE 8080
CMD ["python","-m","http.server","8080","--bind","0.0.0.0"]
EOF
docker build --platform linux/amd64 -t practice-web:v1 .
docker run -d --name practice-web-v1 -p 127.0.0.1:18080:8080 practice-web:v1
curl --retry 5 --retry-connrefused -fsS http://127.0.0.1:18080/
docker stop practice-web-v1
docker rm practice-web-v1
```

Expect release-v1. If a command fails, stop and investigate before continuing. The Python server is for the lab only. Use a reviewed image pinned by digest for a real deployment.

## Optional AWS practical

Storage, vulnerability scanning options, tasks, network traffic, public IPv4 and logs may generate charges. Do not create a NAT gateway for this lab.

1. ECR → Private repositories → Create. Name practice-web, enable immutable tags and keep encryption. Copy the URI ending in /practice-web. Use authorized temporary CLI credentials. Check the account and Region before login.

```bash
aws sts get-caller-identity
read -rp 'Private ECR repository URI without tag: ' REPO
REGISTRY=${REPO%%/*}
case "$REPO" in
  *.dkr.ecr.ap-south-1.amazonaws.com/practice-web)
    aws ecr get-login-password --region ap-south-1 |
      docker login --username AWS --password-stdin "$REGISTRY" &&
    docker tag practice-web:v1 "$REPO:v1" &&
    docker push "$REPO:v1" ;;
  *) echo 'Check the Mumbai ECR URI' ;;
esac
```

2. Confirm the image tag and digest in ECR. ECS → Clusters → Create a Fargate-only cluster lab-web. Avoid extra EC2 capacity. Create a dedicated CloudWatch log group /ecs/practice-web with short retention.
3. Task definitions → Create. Select Linux x86-64 Fargate, 0.25 vCPU and 0.5 GB. Set a dedicated task execution role with the normal ECR pull and log stream permissions. The application needs no task role. Use your full image URI tagged v1, TCP 8080 and awslogs with that group, Mumbai and stream prefix lab.
4. Add a container health check as a CMD-SHELL command. Use interval 15 seconds, timeout 5 seconds, retries 3 and start period 10 seconds.

```text
python -c "import urllib.request as u; assert u.urlopen('http://127.0.0.1:8080/',timeout=3).read().strip()==b'release-v1'" || exit 1
```

5. In the cluster select Run new task, Fargate, one standalone task. For this exercise choose one dedicated public subnet with an internet gateway route, public IP enabled for outbound image pulls, no inbound rules and outbound HTTPS. A private setup needs suitable endpoints or existing egress. No public app port is necessary.

**Pass:** Task reaches RUNNING then HEALTHY, log stream contains successful GET requests and the task image digest matches the ECR image. RUNNING alone is insufficient. A standalone task is not an ECS service and will not automatically maintain desired count.

**Diagnose:** CannotPullContainerError suggests image name, architecture, execution role or egress. ResourceInitializationError can involve logging or networking. Read the stopped reason, container exit code and logs.

**Cleanup:** Stop the lab task and confirm STOPPED. Remove dedicated cluster, unused task definition revisions, log group and lab execution role. Log out with `docker logout "$REGISTRY"`. Remove the lab image and empty repository unless using them for the project.

## Interview practice

1. **What is ECR?** An image registry.
2. **What is ECS?** A container orchestration service.
3. **What is Fargate?** Managed compute for tasks or pods.
4. **What is a task definition?** A versioned workload specification.
5. **What is a task?** A running or stopped instantiation of that definition.
6. **What is a service?** A controller maintaining desired tasks.
7. **What is an image digest?** A content identifier.
8. **Why immutable tags?** To prevent overwriting a release tag.
9. **What does the execution role enable?** ECR pulls and log delivery for this task.
10. **What does the task role enable?** Application access to AWS APIs.
11. **What is awsvpc?** Networking with a task network interface.
12. **Does EXPOSE publish a port?** No.
13. **Why bind localhost locally?** To restrict host-side access.
14. **Why no inbound rule in the lab?** The health probe runs inside the container.
15. **What checks readiness here?** A command verifying the HTTP body.
16. **How do you inspect a failure?** Stopped reason, exit code and logs.
17. **What if CPU architecture differs?** The image may fail to execute.
18. **How to roll back?** Redeploy a known working definition and image digest.
19. **Why avoid latest?** The tag may not identify a reproducible release.
20. **What remains billable after stop?** Retained images, logs and separate infrastructure.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/AmazonECR/latest/userguide/docker-push-ecr-image.html) · [AWS guide 2](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/getting-started-fargate.html)

[Lab 6](AWS-SSM-SECRETS-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 8](AWS-EKS-PRACTICAL.md)
