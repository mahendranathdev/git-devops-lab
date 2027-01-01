# DevOps Lab

Choose a topic or start with the [DevOps and AI roadmap](01-Roadmap/DEVOPS-ENGINEER-AI-ROADMAP.md). Open a lesson to read it on GitHub, or use its PDF for offline study.

[FastAPI CI/CD](#fastapi-with-jenkins-and-docker) · [Roadmap](#roadmap) · [Git](#git) · [Linux](#linux) · [Python](#python) · [Bash](#bash) · [Containers](#containers) · [AWS](#aws)

Run lab commands from the repository root unless the lesson specifies another directory.

## FastAPI with Jenkins and Docker

**Jenkins from scratch** · [Beginner lesson](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/06-Containers/JENKINS-FROM-SCRATCH.md) · [8-page PDF](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/06-Containers/JENKINS-FROM-SCRATCH.pdf)

Learn where to add a node, write a first Jenkinsfile, extend CI with a deployment parameter and practice 20 interview questions. **Lab status on 1 January 2027**  
 Poll SCM was tested and then switched off. Start builds manually.

[Full Jenkinsfile](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/Jenkinsfile) · [Agent service](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/ops/jenkins-fastapi.service) · [Dockerfile](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/ops/Dockerfile) · [Build exclusions](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/ops/Dockerfile.dockerignore) · [Compose](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/ops/compose.yaml)

**FastAPI delivery lab** · [Step-by-step guide and troubleshooting](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/06-Containers/FASTAPI-JENKINS-RUNBOOK.md) · [9-page PDF](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/06-Containers/FASTAPI-JENKINS-RUNBOOK.pdf)

Reproduce the Jenkins agent setup, run seven tests, deploy with Docker Compose and verify SCM polling. Section 8 explains the errors we encountered. Section 9 covers recovery.

The [issue tracker](issue_api.py) runs on a Rocky Linux host. Start a build to test the checked-out revision of `fastapi-agent-docker-lab`. A deployment requires selecting `DEPLOY_LAB` when starting a build.

```mermaid
flowchart TD
    A[Manual build of lab branch] --> B[Jenkins checkout]
    B --> C[Python 3.12 environment and dependencies]
    C --> D[Run unit tests]
    D -->|Fail| E[Stop build]
    D -->|Pass| F{DEPLOY_LAB enabled?}
    F -->|No| G[Finish CI]
    F -->|Yes| H[Build and start with Docker Compose]
    H --> I[Check container health and HTTP response]
```

### Run the tests locally

From the repository root on Linux with Python 3.12 installed, run the same [test suite](test_issue_api.py) as Jenkins.

```bash
python3.12 -m venv .venv
.venv/bin/python -m pip install -r fastapi-requirements.txt
.venv/bin/python -m unittest -v test_issue_api
```

### Configure and verify Jenkins

1. Use a trusted Linux agent labeled `python312` with Git, `/bin/python3.12`, Docker and Compose. The [systemd template](ops/jenkins-fastapi.service) expects Java, the agent JAR, a local `agent.env` defining `JENKINS_URL`, and a separate secret file. Keep credentials outside Git.
2. Configure the `fastapi-docker-cicd` job as **Pipeline script from SCM** with branch `*/fastapi-agent-docker-lab` and script path [Jenkinsfile](Jenkinsfile). Run **Build Now** once to establish the baseline.
3. Optional polling exercise only. In **Triggers**, enable **Poll SCM** with `H/5 * * * *`. Jenkins checks about every five minutes. After a commit, look for **Started by an SCM change** in the console and confirm the deployment stage was skipped. Clear **Poll SCM** and save to return to manual builds.
4. To deploy, choose **Build with Parameters**, select **DEPLOY_LAB** and click **Build**. After tests pass, Jenkins builds the [image](ops/Dockerfile) and starts the [Compose project](ops/compose.yaml) on the agent host.

### Check the deployed API

Run these checks on the agent host. The API binds to loopback and stores lab data in the `issues` volume.

```bash
docker compose -p fastapi-issue-lab -f ops/compose.yaml ps
curl -fsS http://127.0.0.1:18080/
```

**Lab result on 1 January 2027**  
Seven tests passed. After the parameterized deployment, the container was running and the root endpoint returned `{"status":"ok"}`. This check confirms the API responds. It does not test issue persistence after a restart.

## Roadmap

- [DevOps and AI study plan](01-Roadmap/DEVOPS-ENGINEER-AI-ROADMAP.md) · [PDF](01-Roadmap/DEVOPS-ENGINEER-AI-ROADMAP.pdf)

## Git

- [Git commands](02-Git/COMMANDS.md)
- [HEAD and detached HEAD](02-Git/HEAD.md)
- [Undo changes and work with remotes](02-Git/UNDO-AND-REMOTES.md)
- [Merge, rebase and conflicts](02-Git/MERGE-VS-REBASE.md)
- [Practice labs](02-Git/LABS.md)
- [Interview questions](02-Git/INTERVIEW.md)
- [Video chapters](02-Git/VIDEO.md)

## Linux

- [Operating systems](03-Linux/OPERATING-SYSTEMS.md)
- [Boot process](03-Linux/LINUX-BOOT-PROCESS.md)
- [Process management](03-Linux/LINUX-PROCESS-MANAGEMENT.md)
- [systemd and services](03-Linux/LINUX-SYSTEMD-AND-SERVICE-MANAGEMENT.md)
- [Filesystems and inodes](03-Linux/LINUX-FILESYSTEMS-AND-INODES.md)
- [Disk management and LVM](03-Linux/LINUX-DISK-MANAGEMENT-AND-LVM.md)
- [Networking](03-Linux/LINUX-NETWORKING.md)
- [Memory management](03-Linux/LINUX-MEMORY-MANAGEMENT.md)
- [Memory and swap](03-Linux/LINUX-MEMORY-AND-SWAP.md) · [PDF](03-Linux/LINUX-MEMORY-AND-SWAP.pdf)
- [CPU and load average](03-Linux/LINUX-CPU-AND-LOAD-AVERAGE.md) · [PDF](03-Linux/LINUX-CPU-AND-LOAD-AVERAGE.pdf)
- [Disk I/O and troubleshooting](03-Linux/LINUX-DISK-IO-AND-TROUBLESHOOTING.md) · [PDF](03-Linux/LINUX-DISK-IO-AND-TROUBLESHOOTING.pdf)
- [Logging and troubleshooting](03-Linux/DEVOPS-LOGGING-AND-TROUBLESHOOTING.md) · [PDF](03-Linux/DEVOPS-LOGGING-AND-TROUBLESHOOTING.pdf)

## Python

- [Python and FastAPI](04-Python/PYTHON-FASTAPI.md)

## Bash

- [Bash automation](05-Bash/DEVOPS-BASH-AUTOMATION.md) · [PDF](05-Bash/DEVOPS-BASH-AUTOMATION.pdf)

## Containers

- [Docker interview guide · 40 questions, commands, VMs, Dockerfile and troubleshooting](06-Containers/DOCKER-INTERVIEW-GUIDE.md) · [PDF](06-Containers/DOCKER-INTERVIEW-GUIDE.pdf)
- [Docker Day 1 · FastAPI lab](06-Containers/DOCKER-DAY-01.md) · [PDF](06-Containers/DOCKER-DAY-01.pdf)

- [Namespaces, cgroups, Docker and Kubernetes](06-Containers/DEVOPS-NAMESPACES-CGROUPS-DOCKER-KUBERNETES.md) · [PDF](06-Containers/DEVOPS-NAMESPACES-CGROUPS-DOCKER-KUBERNETES.pdf)
- [Docker and Jenkins lab](06-Containers/DEVOPS-LINUX-DOCKER-JENKINS.md) · [PDF](06-Containers/DEVOPS-LINUX-DOCKER-JENKINS.pdf)

## AWS

[S3 versioning and file recovery · Console walkthrough, diagrams and 20 interview answers](07-AWS/S3-VERSIONING-AND-RECOVERY.md)

[S3 Lifecycle, storage classes and Glacier · Console lab, cost comparison and 20 interview answers](07-AWS/S3-LIFECYCLE-AND-GLACIER.md)

**[AWS console practice · 14 days, S3 recovery and 20 interview answers](07-AWS/AWS-CONSOLE-PRACTICE.md)**

[EC2 role and S3 AccessDenied lab](07-AWS/EC2-IAM-S3-LAB.md) · [PDF](07-AWS/EC2-IAM-S3-LAB.pdf)

**[All 14 days in one handbook](07-AWS/AWS-HANDBOOK.md)** · [Practice log and interview scorecard](07-AWS/AWS-PRACTICE-LOG.md)

**[14-day practical workbook · 280 interview answers across the course](07-AWS/AWS-14-DAY-WORKBOOK.md)**

**[All 20 AWS DevOps lessons · practical commands, diagrams and interview answers](07-AWS/AWS-ALL-TOPICS.md)**

**[Start here · Cloud DevOps study notes, 14-day plan and incident interviews](07-AWS/CLOUD-DEVOPS-STUDY-GUIDE.md)**

- [01 · AWS foundations, Floci and 20 interview answers](07-AWS/AWS-FOUNDATIONS.md) · [PDF](07-AWS/AWS-FOUNDATIONS.pdf)
- [02 · AWS architecture, VPC, hybrid networking, governance and 20 interview answers](07-AWS/AWS-ARCHITECTURE.md) · [PDF](07-AWS/AWS-ARCHITECTURE.pdf)
- [03 · Cloud DevOps workbook · practical labs, hiring signals and 60 more interview answers](07-AWS/DEVOPS-WORKBOOK.md) · [PDF](07-AWS/DEVOPS-WORKBOOK.pdf)
- [04 · AWS services reference and operational checks](07-AWS/AWS-SERVICES-REFERENCE.md)
- [05 · AWS production system design, diagrams and 20 interview answers](07-AWS/AWS-SYSTEM-DESIGN.md)
- [06 · AWS IAM, production troubleshooting and 20 interview answers](07-AWS/AWS-IAM.md) · [Floci IAM lab](07-AWS/floci-iam-lab.sh)
- [07 · AWS VPC, seven-step Floci lab and 20 interview answers](07-AWS/AWS-VPC.md) · [VPC lab script](07-AWS/floci-vpc-lab.sh)
- [08 · Day 3 EC2 operations and 20 interview answers](07-AWS/AWS-EC2.md) · [Floci lifecycle script](07-AWS/floci-ec2-lab.sh)
- [Python rollback drill](07-AWS/cloud-drill.py) · Run `python3 07-AWS/cloud-drill.py` locally. [Terraform subnet exercise](07-AWS/network/main.tf) · See workbook section 4.
- [Local Floci S3 exercise](07-AWS/floci-s3-lab.sh) · Run `bash 07-AWS/floci-s3-lab.sh` on the Floci host after reading section 6 of AWS foundations.

---

## Git & GitHub for DevOps

[167 command examples](02-Git/COMMANDS.md) · [31 video chapters](02-Git/VIDEO.md) · [20 interview answers](02-Git/INTERVIEW.md) · [Practical labs](02-Git/LABS.md)

[Git HEAD and detached HEAD](02-Git/HEAD.md) · Seven-step practice lab, diagrams and commit recovery

[Git reset, revert, fork, fetch and push](02-Git/UNDO-AND-REMOTES.md) · Ten practice steps, diagrams and Linux flock

[Git merge vs rebase and conflict resolution](02-Git/MERGE-VS-REBASE.md) · Compare histories and resolve conflicts in a seven-step lab

[Operating systems for DevOps](03-Linux/OPERATING-SYSTEMS.md) · 77 playlist entries, diagrams and Linux exercises

[Python and FastAPI for DevOps](04-Python/PYTHON-FASTAPI.md) · Issue tracker, syntax, video chapters and tests

## What does Git actually save?

A normal commit records the contents selected by the last `git add`. Follow one file through the diagram, then predict what each of the three read commands below will print.

```mermaid
flowchart TD
W["Working file · what you edit"] -->|git add| I["Index · next snapshot"]
I -->|git commit| L["Local branch · saved commits"]
L -->|git push| G["GitHub branch"]
G -->|git fetch| R["origin/main · local tracking reference"]
R -->|git merge origin/main| L
I -->|git restore file| W
```

### Try it in a new Linux practice directory

Use Bash and Git 2.28 or newer. The temporary directory keeps these changes separate from your existing work. The example identity applies only inside it.

```bash
mkdir -p ~/git-practice
cd "$(mktemp -d ~/git-practice/session-XXXXXX)"
git init -b main
git config user.name "Lab User"
git config user.email "lab@example.com"
echo Linux > server.txt
git add server.txt
echo DevOps > server.txt
git commit -m "Record the Linux baseline"
cat server.txt
git show :server.txt
git show HEAD:server.txt
git status --short
```

| After this action | File on disk | Index | Local HEAD | GitHub |
|---|---|---|---|---|
| Write Linux | Linux | Empty | No commit | Unchanged |
| Stage the file | Linux | Linux | No commit | Unchanged |
| Write DevOps | DevOps | Linux | No commit | Unchanged |
| Commit normally | DevOps | Linux | Linux | Unchanged |

**Why does status still report a modification?** The second write happened after staging. The commit saved Linux. The index still contains Linux and matches HEAD, so there is nothing staged for the next commit. The working file contains DevOps. No push occurred.

## Choose a command by task

1. [Install and configure](02-Git/COMMANDS.md#install-and-configure)
2. [Start and inspect](02-Git/COMMANDS.md#start-and-inspect)
3. [Choose changes and commit](02-Git/COMMANDS.md#choose-changes-and-commit)
4. [Read history and compare](02-Git/COMMANDS.md#read-history-and-compare)
5. [Unstage, undo and recover](02-Git/COMMANDS.md#unstage-undo-and-recover)
6. [Files and exclusions](02-Git/COMMANDS.md#files-and-exclusions)
7. [Branches and merges](02-Git/COMMANDS.md#branches-and-merges)
8. [Remotes and synchronization](02-Git/COMMANDS.md#remotes-and-synchronization)
9. [Pause, replay and release](02-Git/COMMANDS.md#pause-replay-and-release)
10. [GitHub CLI](02-Git/COMMANDS.md#github-cli)

## Run the practical labs

Clone the private repository using an account with access and a configured SSH key. The scripts run in separate temporary repositories. Inspect each script before running it as a regular Linux user.

```bash
git clone git@github.com:mahendranathdev/git-devops-lab.git
cd git-devops-lab
bash lab.sh
bash conflict.sh
```

The first lab builds a monitoring script, merges a CPU feature, stashes a kernel check and tags a release. The second deliberately creates a port conflict, then resolves it. Keep terminal output with host details private.

For the interactive version, open **web/git.html** in a browser after cloning. Keep the two JavaScript files beside it. You can also [open the hosted replay](https://devops-sprint-mp-2714.yellowdrift128.chatgpt.site/git.html) if you have access.
