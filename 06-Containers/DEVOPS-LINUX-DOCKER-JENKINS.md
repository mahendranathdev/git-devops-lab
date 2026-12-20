# Linux, Docker and Jenkins for DevOps

**Goal** • Take one Git commit through tests, an image build, a disposable deployment and a live HTTP check. Connect the result to the Linux and Nagios skills you already use. This is a lab for a dedicated machine. It does not deploy to production.

### 1. See the whole workflow

```mermaid
flowchart TD
 A["Git checkout"] --> B["Bash tests"]
 B -->|Pass| C["Docker build"]
 C --> D["Compose lab"]
 D --> E["HTTP checks"]
 E -->|Pass| F["Record success"]
 E -->|Fail| G["Inspect logs"]
```

Both paths need cleanup. A failure before the image build should stop the pipeline. A failure after startup should keep enough evidence to diagnose the issue while removing disposable resources.

### 2. Start from your existing experience

| Current skill | DevOps application | Evidence to produce |
|---|---|---|
| Linux operations | Inspect a build agent and compare its environment with your terminal. | Explain one failure using PID, permissions, port or log evidence. |
| Nagios checks | Define which result should block a release. | Demonstrate both a passing and failing check. |
| Bash | Turn the same checks into tested scripts. | Run the same Git version locally and on an agent. |
| Docker | Package the API and validate the running image. | Show the exact image tag, ports and health status. |
| Jenkins | Run the sequence on each trusted change. | Keep a failed build and a corrected build with notes. |

### 3. Use the existing repository

Start with DEVOPS-BASH-AUTOMATION.md, bash-basics.sh, check-api.sh and run-api-ci.sh. The Docker lab adds Dockerfile.lab, Dockerfile.lab.dockerignore, compose.lab.yaml and docker-ci-lab.sh. The pipeline definition is Jenkinsfile.lab.

**Scope** • This guide covers the practical commands for this project and gives command discovery paths for more options. Linux distributions, Docker plugins and Jenkins installations differ. Use local help alongside the versioned references at the end.

## Linux checks before a build

### 4. Identify the worker and its limits

```bash
whoami
id
pwd
cat /etc/os-release
uname -r
command -v bash python3.12 curl git docker
nproc
uptime
free -h
df -h .
df -i .
```

**Interpretation** • Check the account and working directory before diagnosing a permission error. Check available RAM, filesystem capacity and free inodes. A full inode table can block new files even if gigabytes remain. Verify the available programs individually if a tool is missing.

### 5. Trace a failed application from the network inward

```bash
ip -br address
ip route
getent hosts localhost
ss -lntp 'sport = :18081'
ps -eo pid,ppid,user,stat,comm,pcpu,rss --sort=-pcpu | head
systemctl status docker --no-pager -l
journalctl -u docker -b -n 40 --no-pager
```

**What to expect** • getent uses the host's configured name resolution. ss shows listening sockets and process details where permitted. Docker port forwarding may use network rules without a visible user-space listener. Verify with docker compose port and curl too. The systemd commands assume a system service. Rootless engines may use systemctl --user instead.

### 6. Inspect source and permissions

```bash
git status --short
git log -1 --oneline
git diff --check
ls -l check-api.sh
stat check-api.sh
bash -n check-api.sh
```

Running bash check-api.sh requires read access. For direct execution, set the executable bit deliberately with chmod u+x on a file you own. Check parent directory traversal permissions and SELinux context where applicable. Avoid world-writable permissions. Before sharing logs, redact internal addresses and credentials.

**Find more options** • Use man ps, man ss, help read, help trap and type -a python. A builtin uses Bash help. External commands usually offer a manual or --help.

## Docker versions and modern commands

### 7. Identify your actual installation

```bash
docker context show
docker version
docker info --format '{{.Driver}}'
docker compose version
docker buildx version
docker system df
```

The client and server can have different versions. A remote context may point at another machine. Confirm it is a dedicated local lab before any build, start or cleanup operation. Desktop, Engine, Compose and Buildx have independent release numbers.

### Release snapshot • 18 December 2026

| Component | Verified release | What to learn |
|---|---|---|
| Docker Engine | 29.10.2, 10 December | The release includes security fixes and a BuildKit update. Check daemon and builder versions separately. |
| Docker Compose | 5.8.1, 27 November | The release improves waiting for all replicas. Practice waiting for health instead of sleeping for a fixed time. |
| Docker Desktop | 4.103.0, 15 December | Desktop bundles Engine 29.10.2. A standalone Linux daemon does not require Desktop. |
| Jenkins LTS | 2.580.3, 25 November | Review the upgrade guide and Java and plugin compatibility before changing a controller. |

**What changed** • Fresh Engine 29 installations use the containerd image store by default. An upgraded daemon can retain its older store. Do not assume the backend solely from the version. Compose v5 continues the Compose Specification. Use docker compose and omit obsolete top-level version declarations in new lab files.

**BuildKit and Buildx** • BuildKit executes builds. Buildx offers builder selection, caching and multi-platform workflows. Check docker buildx ls and docker buildx inspect. A single-platform build with --load places the result in the local image store. Publishing with --push is a separate action.

**Update practice** • Compare release notes with your installed versions. Verify backups and a rollback plan, test on a lab worker, then schedule any production change through the normal change process. The snapshot is a study reference. It is not an instruction to upgrade.

## Build a small application image

### 8. Read Dockerfile.lab from top to bottom

```dockerfile
FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 HOME=/home/lab
RUN groupadd --gid 10001 lab && useradd --uid 10001 --gid 10001 --create-home lab \
    && mkdir -p /home/lab/.fastapi-study && chown lab:lab /home/lab/.fastapi-study
WORKDIR /app
COPY fastapi-requirements.txt .
RUN python -m pip install --no-cache-dir -r fastapi-requirements.txt
COPY issue_api.py .
USER 10001:10001
EXPOSE 8000
CMD ["python","-m","uvicorn","issue_api:app","--host","0.0.0.0","--port","8000"]
```

**Base and identity** • The image supplies Python. The build creates a non-root account and a writable folder for the application's JSON data. HOME matters because issue_api.py uses the user's home directory. The numeric UID and GID identify file ownership inside the container.

**Layers and reuse** • Copy dependencies first. Changing only issue_api.py allows the dependency layer to be reused when the cache is available. The slim base tag can change. For a controlled release, pin a reviewed digest and track security updates. Pinned direct Python packages alone do not guarantee byte-for-byte reproducibility.

**Runtime** • USER changes the runtime account. EXPOSE documents the container port. It does not publish that port. Uvicorn listens on the container's interfaces. The Compose file limits host exposure to loopback.

### 9. Check the build context

```text
**
!fastapi-requirements.txt
!issue_api.py
!Dockerfile.lab
```

Dockerfile.lab.dockerignore excludes the repository by default and includes the two inputs needed by COPY plus the lab Dockerfile. Keep secrets outside the context. Never put secrets into a Dockerfile layer or a committed environment file.

```bash
docker buildx ls
docker buildx build --load -f Dockerfile.lab -t issue-api-lab:local .
docker image inspect issue-api-lab:local --format '{{.Config.User}}'
docker image history issue-api-lab:local
```

Expect the configured user to be 10001:10001. Inspect history locally before sharing. An image becomes a container only after it is started.

## Compose, ports and persistent storage

### 10. Read compose.lab.yaml

```yaml
services:
  api:
    image: "issue-api-lab:${LAB_TAG:-local}"
    build:
      context: .
      dockerfile: Dockerfile.lab
    ports:
      - "127.0.0.1:${LAB_PORT:-18081}:8000"
    volumes:
      - issues:/home/lab/.fastapi-study
    healthcheck:
      test:
        - CMD
        - python
        - -c
        - "import urllib.request as u; u.urlopen('http://127.0.0.1:8000/',timeout=2)"
      interval: 5s
      timeout: 3s
      retries: 6
volumes:
  issues: {}
```

**Networking** • A service on the Compose network can use the service name api and container port 8000. Your host uses 127.0.0.1:18081. Inside the API container, 127.0.0.1 refers to that container. The health check runs inside it. The Bash smoke test runs on the host.

**Storage** • The named volume stores the JSON file across container replacements. Keep a single worker and replica for this file-backed app. Move shared writes to a database before scaling. This is a practice service, without public-facing authentication.

### 11. Start and verify the manual lab in Bash

```bash
source .venv/bin/activate
dc=(docker compose -p issuepractice -f compose.lab.yaml)
"${dc[@]}" config -q
"${dc[@]}" up -d --build --wait --wait-timeout 90
"${dc[@]}" ps
"${dc[@]}" port api 8000
PORT=18081 bash check-api.sh
```

Use the activated environment from the Bash guide and a free port. Start from a clean shell with LAB_PORT and LAB_TAG unset. If the port is busy, export LAB_PORT=18082 before startup and use PORT=18082 for the smoke check. Stop the manual lab before running Jenkins on the same host.

## Troubleshoot and recover a container

### 12. Use these checks in the same Bash shell

```bash
dc=(docker compose -p issuepractice -f compose.lab.yaml)
"${dc[@]}" logs --tail 60 --timestamps api
"${dc[@]}" exec -T api id
"${dc[@]}" exec -T api python --version
cid=$("${dc[@]}" ps -q api)
docker inspect --format '{{.State.Health.Status}}' "$cid"
docker stats --no-stream "$cid"
docker network ls
docker volume ls
```

If cid is empty, inspect docker compose -p issuepractice -f compose.lab.yaml ps -a and the logs first. Avoid dumping full container environment values into shared reports.

### 13. Read the failure before restarting

| Symptom | First check | Next decision |
|---|---|---|
| Port already allocated | Check the loopback port, project name and other running containers. | Select a free lab port. Leave unrelated services alone. |
| Health check fails | Compare startup logs with the internal health command. | Confirm the API listens on 8000 and serves the root path. |
| Healthy but host request fails | Compare published port with the URL. | Check host forwarding and the active Docker context. |
| New issue cannot be saved | Check the runtime UID and data mount ownership. | Preserve the volume and correct ownership through a planned migration. |

### 14. Stop and repeat safely

```bash
"${dc[@]}" stop api
"${dc[@]}" start api
"${dc[@]}" ps
"${dc[@]}" down
```

These commands change only the named lab when the array is defined as above. Wait for health before testing a restarted service. Ordinary down removes this project's containers and network while retaining its named volume. Do not use down -v on persistent data. Rebuilding an image and recreating a container are different operations.

**Recovery practice** • Record a known-good image ID before changing a build. Rehearse selecting the prior immutable image, recreating only the lab service and checking the version and endpoint. A container rollback cannot undo an incompatible data migration.

## Jenkins • Connect Git to Bash

### 15. Configure a disposable practice job

Use a Pipeline job with the trusted repository as its SCM source. Set the script path to Jenkinsfile.lab. Use a dedicated Linux agent labelled linux-docker-lab with Git, Bash, curl, Python 3.12 with venv and a local Docker Engine with Compose and Buildx. Keep ports 18080 and 18081 free.

```groovy
pipeline {
    agent { label 'linux-docker-lab' }
    options {
        disableConcurrentBuilds()
        timeout(time: 15, unit: 'MINUTES')
    }
    stages {
        stage('Prepare') {
            steps {
                sh 'bash -n bash-basics.sh && bash -n check-api.sh && bash -n run-api-ci.sh'
                sh 'python3.12 -m venv .venv'
                sh '.venv/bin/python -m pip install -r fastapi-requirements.txt'
            }
        }
        stage('Test') {
            steps {
                sh 'PATH="$PWD/.venv/bin:$PATH" bash run-api-ci.sh'
            }
        }
        stage('Disposable Docker lab') {
            steps {
                sh 'bash docker-ci-lab.sh'
            }
        }
    }
}
```

**Prepare** • A Pipeline from SCM normally checks out the source on the agent. The script checks Bash syntax, creates an isolated environment and installs the pinned dependencies. Each sh step starts a separate shell. PATH is set explicitly when calling Bash.

**Test** • The runner starts a temporary Uvicorn process. The tests and live checks must pass before the Docker stage. A failing shell step normally stops subsequent stages. A successful test build is evidence for CI. This lab does not publish images or update production.

**Worker isolation** • Use a disposable agent for trusted work. Docker daemon access is powerful. Do not run untrusted pull request code on a privileged agent, mount the daemon socket into arbitrary builds or put secrets in the pipeline. Avoid running builds on the controller.

## Jenkins • Test a disposable deployment

### 16. Follow docker-ci-lab.sh

```bash
#!/usr/bin/env bash
# Only use with an isolated, local Docker daemon on a dedicated lab worker.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
commit=$(git rev-parse --short=12 HEAD)
suffix=$(python3 -c 'import secrets; print(secrets.token_hex(5))')
export LAB_TAG="$commit-$suffix"
export LAB_PORT=18081
dc=(docker compose -p "issueci-$suffix" -f compose.lab.yaml)
"${dc[@]}" config -q
cleanup() {
    local result=$?
    trap - EXIT
    if (( result != 0 )); then
        "${dc[@]}" logs --tail 30 api >&2 || true
    fi
    # Remove only this randomly named CI project's disposable data.
    "${dc[@]}" down -v || result=1
    exit "$result"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
"${dc[@]}" up --build --wait --wait-timeout 90
PATH="$PWD/.venv/bin:$PATH" PORT="$LAB_PORT" bash check-api.sh
echo "Checked local image issue-api-lab:$LAB_TAG"
```

**Why unique names matter** • The image carries the short Git revision and a random suffix. The Compose project gets a separate network and volume. Each run still needs its own free host port, so use an isolated agent. The script assumes the local Python environment has already been prepared.

**What gets deleted** • The EXIT trap removes this run's containers, network and disposable named volume, including its lab data. It does not prune Docker or remove previous builds. Failed commands request recent logs. If the agent crashes, the trap may not run. Use isolated workers with a defined retirement policy. Keep this script away from production hosts.

### 17. Progress from CI to delivery

For a later exercise, tag the tested image with a traceable version, publish to an authorized private registry and deploy the same digest to staging. Verify it before any approved production change. Keep the previous digest and test rollback with compatible data. Never rebuild a different image under the same release label.

## Interview practice and next steps

### Five short evening labs

**Session 1** • Run bash-basics.sh, explain the three exits and change one sample input. **Session 2** • Run the seven tests and the automatic API check. Explain why a port conflict should fail.

**Session 3** • Build the image and use Compose to prove that internal and external checks agree. **Session 4** • Create a Jenkins lab job and compare the first failing stage with a successful run.

**Session 5** • Write a short incident report with the commit, observed failure, evidence, correction and recovery measurement. Ask AI for two competing explanations using only sanitized lab logs. Test both before accepting either.

### Questions for your next interview

1. **How do you distinguish an image from a container?** An image supplies the packaged filesystem and defaults. A container runs an instance with its own runtime state.
2. **Why can a healthy container be unreachable?** The internal probe can succeed while a host port or proxy route is wrong.
3. **Why is a separate CI worker useful?** It isolates test data and prevents build commands from interfering with production workloads.
4. **What would you do when tests pass but the image fails?** Compare the Python dependencies, runtime UID, filesystem permissions, startup command and port mapping.
5. **How does Nagios experience transfer?** I already define service checks and investigate alerts. I can apply the same checks before release, explicitly deciding which results should block delivery.

**Next topic after this lab** • Learn image registries, immutable release references, credentials and rollback. Continue with AWS networking and IAM, Terraform and Ansible, Kubernetes, observability and secure AI-assisted incident review. You can practice interview answers while building.

### Official references and release tracking

- [Docker Engine 29 releases](https://docs.docker.com/engine/release-notes/29/)
- [Docker Compose releases](https://github.com/docker/compose/releases)
- [Docker Desktop releases](https://docs.docker.com/desktop/release-notes/)
- [Docker containerd image store](https://docs.docker.com/engine/storage/containerd/)
- [Docker Compose up](https://docs.docker.com/reference/cli/docker/compose/up/)
- [Jenkins LTS releases](https://www.jenkins.io/changelog-stable/)
- [Jenkins Pipeline syntax](https://www.jenkins.io/doc/book/pipeline/syntax/)


## Command practice • Linux and Bash

### 18. Files, directories, permissions and archives

This exercise writes only to a fresh private temporary directory. Read the paths first. It removes just its own practice files when finished. Run this block together in Bash.

```bash
(
    set -eu
    lab=$(mktemp -d)
    cd "$lab"
    mkdir reports
    printf 'api 200\napi 502\napi 502\n' > reports/events.log
    cp reports/events.log reports/copy.log
    mv reports/copy.log reports/old.log
    chmod 600 reports/old.log
    ls -lah reports
    find reports -type f -name '*.log'
    grep -n '502' reports/events.log
    awk '{print $2}' reports/events.log | sort | uniq -c
    sed -n '1,2p' reports/events.log
    wc -l reports/events.log
    tar -czf logs.tar.gz reports
    tar -tzf logs.tar.gz
    du -sh reports
    rm -- reports/events.log reports/old.log logs.tar.gz
    rmdir reports
    cd /
    rmdir "$lab"
)
```

**Read the output** • The count should show one 200 and two 502 responses. chmod 600 gives the owner read and write access and removes group and other permissions. The tar commands create and list a compressed archive. df measures the filesystem. du measures the selected files.

### 19. Practice job control

```bash
sleep 20 &
practice_pid=$!
ps -p "$practice_pid" -o pid,ppid,stat,comm
wait "$practice_pid"
echo "$?"
```

In an interactive shell use jobs -l to inspect your own background jobs. Use fg and bg for your jobs. A normal termination request uses SIGTERM. Never send a signal to a PID from a stale example. For services, check the unit, dependencies, impact and restart policy first.

## Command practice • Docker CLI

### 20. Understand the container lifecycle

Use these commands with the manually built issue-api-lab:local image and an unused local port. This standalone container has no persistent volume. Use synthetic data only. Run each step only if the previous one succeeds.

```bash
docker image ls
docker run -d --name issue-demo -p 127.0.0.1:18082:8000 issue-api-lab:local
docker ps
docker ps -a
docker port issue-demo
docker logs --tail 20 issue-demo
docker exec issue-demo id
docker top issue-demo
docker stats --no-stream issue-demo
docker stop issue-demo
docker start issue-demo
docker logs --tail 10 issue-demo
```

**Cleanup** • Only if you created issue-demo in this exercise, run docker stop issue-demo followed by docker rm issue-demo. Removing a container discards its writable layer. A name collision is a reason to stop and choose a different name. Do not remove someone else's container.

### 21. Learn the remaining command families

| Command group | How to explore it | What to demonstrate |
|---|---|---|
| Images | docker image --help | Pull, inspect, tag and compare a tag with an immutable digest. |
| Builds | docker buildx --help | Explain build layers, cache, target platforms and image output. |
| Storage | docker volume --help | Create a named lab volume and inspect its mounts. |
| Networking | docker network --help | Explain bridge networks, service names and host publishing. |
| Compose | docker compose --help | Compare build, pull, up, exec, logs, restart and down. |
| Registry | docker login --help | Explain credential helpers and authorized pushes. Keep tokens out of shell history. |

**Operations tip** • Pulling an image updates the local image cache. An already running container keeps its current image. Review the intended tag or digest, then explicitly recreate the lab service and verify the running image. Avoid broad cleanup commands on shared hosts.

## Command practice • Jenkins and Git

### 22. Know what runs where

**Controller** • Schedules the job and keeps its build record. **Agent** • Checks out the code and runs the commands. **Workspace** • Holds the checkout and temporary build files. Separate shell invocations do not automatically retain a previous shell's exported variables.

```bash
git status --short
git branch --show-current
git rev-parse --short=12 HEAD
git log -3 --oneline
git diff --stat
git diff --cached --stat
git ls-files -- '*.sh'
```

A CI checkout can use a detached HEAD. In that case the branch command may print nothing. Use the commit ID to identify the source. git diff shows unstaged tracked changes and git diff --cached shows changes prepared for the next commit.

### 23. Read a Jenkins shell result explicitly

This optional example belongs inside a Declarative Pipeline steps block. The synthetic input deliberately contains one failure. The example marks the build unstable to demonstrate a warning policy. Keep required release checks as hard failures.

```groovy
script {
    int rc = sh(
        script: 'bash bash-basics.sh demo 200 502',
        returnStatus: true
    )
    if (rc == 1) {
        unstable('Practice check reported a failure')
    } else if (rc != 0) {
        error("Unexpected result: ${rc}")
    }
}
```

**Understand the difference** • By default a failed sh command fails the step. With returnStatus you take responsibility for every code. An unstable build can still run later stages depending on the configuration. Never assume a warning blocks deployment.

### 24. Review your work like an interviewer

Show the exact failing stage and the command that reproduced it. Explain why you used an independent HTTP test, which data the cleanup removes, and how you would confirm recovery. Then repeat the demonstration without editing files on the Jenkins worker.
