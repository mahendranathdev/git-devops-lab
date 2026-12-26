# Day 9 · Jenkins and continuous integration

[Previous day](DAY-08-TERRAFORM-STATE.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-10-ECS.md) · [Interview practice](#20-interview-questions)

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

## 20 interview questions

1. **Controller versus agent?** The controller coordinates work. Agents run build steps.

2. **Why store Jenkinsfile in Git?** Review pipeline changes alongside application changes.

3. **What is a stage?** A named phase such as build, test or publish.

4. **How does a shell failure affect a build?** A nonzero exit normally fails the Jenkins sh step unless handled.

5. **Why use isolated agents?** Reduce stale workspace effects and exposure between builds.

6. **How do you protect secrets?** Use scoped credentials, short-lived roles and trusted jobs. Avoid printing secrets.

7. **Why avoid deploying from arbitrary pull requests?** Untrusted changes can run code with the job's permissions.

8. **Cache or artifact?** A cache accelerates future work. An artifact is a build output used later.

9. **How do you trace a build?** Record source commit, build ID, test results and artifact digest.

10. **How do you reduce flaky tests?** Isolate inputs and timing, preserve logs and fix nondeterministic dependencies.

11. **How do Jenkins triggers work?** Webhooks or schedules start jobs. Verify delivery logs and branch filters when builds are missing.

12. **Why is a job queued?** Look for unavailable executors, offline agents, incompatible labels or concurrency limits.

13. **What is a flaky test?** One that changes result without a relevant code change. Check timing, external dependencies and shared state.

14. **Why add a timeout?** Prevent stuck calls from occupying an agent indefinitely.

15. **How should parallel jobs share outputs?** Use explicit artifact transfer and isolated directories to avoid races.

16. **Why collect test reports after failure?** The failure evidence is often the most valuable output for developers.

17. **Why is masking insufficient?** A job with secret access can still expose transformed values. Limit the trust boundary.

18. **Where do approval gates belong?** Before privileged changes, with trusted reviewers and the exact artifact identity.

19. **Which Jenkins permission matters for deployment?** Restrict job configuration, build triggers and credentials to appropriate identities.

20. **Why archive a build manifest?** It links source, dependencies, test evidence and digest for incident response.
