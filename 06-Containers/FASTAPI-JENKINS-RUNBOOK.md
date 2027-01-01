# FastAPI delivery with Jenkins and Docker

**Mahendranath Prasannan | Rocky Linux 9 | Lab record, 1 January 2027**

Poll SCM was tested and then disabled. Start the job manually to test the current lab branch. To deploy, an operator starts another build with `DEPLOY_LAB` selected. That build repeats the tests, builds the image, starts the container and checks the API.

## 1. Understand the running system

**Controller.** Jenkins runs in Docker on host port 8090. It reads the Jenkinsfile, schedules work and records results. The controller's built-in node and the Linux host have different tool installations.

**Worker.** The inbound agent named `fastapi dash agent` runs as `jenkins-agent` on the Linux host. Its label is `python312`. Java connects to Jenkins over WebSocket. The job uses Git, Python and Docker on this worker.

**Application.** One Uvicorn process serves the issue tracker on container port 8000. Compose publishes it on host loopback port 18080. The named volume `issues` stores data at `/home/api/.fastapi-study`. Use synthetic issues only.

**Observed outcome.** Seven tests passed in 0.221 seconds in the recorded CI run. The systemd journal showed Connected. The operator confirmed a successful deployment, a running container and an OK response. A later README commit triggered CI according to the operator. Reboot recovery and automatic rollback were not tested.

### Choose a starting point

For a new lab, follow sections 2 through 7 on a dedicated disposable host. For the working server, start at section 6 for verification or section 8 for troubleshooting. Do not reinstall the controller or start another agent.

### Check out the project as a regular user

Use a machine with Git installed and an authenticated Git client with access to the private repository. Keep tokens out of the URL. Run subsequent repository commands from this checkout.

```bash
git clone --branch fastapi-agent-docker-lab \
  https://github.com/mahendranathdev/git-devops-lab.git
cd git-devops-lab
git branch --show-current
git log -1 --oneline
ls Jenkinsfile issue_api.py test_issue_api.py fastapi-requirements.txt
ls ops/
```

The branch contains the deployment files. The original `fastapi-cicd` job uses main for CI. Keep the two jobs separate.

## 2. Prepare a clean host and run the tests

**Host preflight.** These commands inspect the host. The recorded setup used Java 21, Python 3.12, systemd 252, Docker Engine and the Compose plugin. Docker was already installed. The clean-host steps below are a reproduction recipe.

```bash
cat /etc/os-release
systemctl --version | head -1
command -v java git docker
java -version
/bin/python3.12 --version
docker --version
docker compose version
systemctl is-active docker
ss -lnt | grep -E ':(8090|18080|18082|18083) '
```

**New Rocky 9 VM only.** As an administrator, install missing packages. Review package transactions before accepting. Skip the Docker repository steps on an existing Docker host. If another runtime conflicts, stop and use a fresh VM. Verify the repository signing key against Docker's installation guide.

```bash
sudo dnf install git curl java-21-openjdk-headless python3.12 python3.12-pip
sudo dnf install dnf-plugins-core
sudo dnf config-manager --add-repo \
  https://download.docker.com/linux/rhel/docker-ce.repo
sudo dnf install docker-ce docker-ce-cli containerd.io \
  docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
```

**Local baseline.** In the project checkout, run as your normal user. Using the interpreter inside the virtual environment avoids mixing packages from another shell or project.

```bash
/bin/python3.12 -m venv .venv
.venv/bin/python -m pip install -r fastapi-requirements.txt
.venv/bin/python -m unittest -v test_issue_api
```

Expect seven tests followed by `OK`. They cover health, defaults, invalid input, update, deletion, parameters and CORS. If a test fails, save the test name and first traceback before changing dependencies.

**Trust boundary.** Docker group membership grants host-level control. Use a dedicated worker for trusted code. Restrict branch writes and job configuration. Never run unreviewed pull requests on this worker. A parameter controls normal deployment behavior but cannot protect the host from a modified Jenkinsfile.

## 3. Set up the controller and inbound agent

**Fresh VM only.** Use an administrator shell for Docker and account setup. If Jenkins already exists, skip creation and use its existing account. This example keeps the UI on loopback. The controller and agent share one host.

```bash
sudo docker run -d --name jenkins --restart unless-stopped \
  -p 127.0.0.1:8090:8080 -v jenkins_home:/var/jenkins_home \
  jenkins/jenkins:lts-jdk21
sudo docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

Use the unlock password privately in the setup wizard. From another computer, forward port 8090 with `ssh -L 8090:127.0.0.1:8090 user@host`, replacing the login and host. Open `http://127.0.0.1:8090/` locally. Install suggested plugins, verify Git and Pipeline, and create an administrator. Keep private HTTP traffic inside the tunnel.

**Git credentials.** In Manage Jenkins > Credentials, add a username and password credential in the appropriate store. Use the GitHub username and a repository-scoped read token as the password. Set ID `github-jenkins`. This credential is separate from the inbound agent secret.

**Linux account.** On a new dedicated lab host only, create the account if missing. Grant Docker access only on an isolated trusted worker. The existing account already had access.

```bash
id jenkins-agent || sudo useradd -m -s /bin/bash jenkins-agent
sudo install -d -o jenkins-agent -g jenkins-agent -m 750 /home/jenkins-agent/agent
sudo usermod -aG docker jenkins-agent
sudo -iu jenkins-agent
```

**Node configuration.** In Manage Jenkins > Nodes > New Node, select Permanent Agent. Set name `fastapi dash agent`, one executor, remote root `/home/jenkins-agent/agent`, label `python312`, and launch by connecting the agent to the controller. Enable WebSocket and save. Open the node page to obtain its own secret.

**Agent shell.** Download from the local controller only on first setup. Skip the download if the JAR already works.

```bash
cd /home/jenkins-agent/agent
curl -fsS http://127.0.0.1:8090/jnlpJars/agent.jar -o agent.jar
java -jar /home/jenkins-agent/agent/agent.jar -version
```

## 4. Connect once and move to systemd

**Optional foreground check.** Skip if the service is running. In Bash as `jenkins-agent`, paste this block and enter the node secret only at the hidden prompt. Keep the terminal open after `Connected`. For a different controller, use its trusted HTTPS URL in both places.

```bash
(
  set -e
  umask 077
  key=$(mktemp)
  trap 'rm -f "$key"' EXIT
  read -rsp 'Node secret: ' secret </dev/tty
  echo
  test -n "$secret"
  printf '%s' "$secret" > "$key"
  unset secret
  java -jar /home/jenkins-agent/agent/agent.jar \
    -url http://127.0.0.1:8090/ -secret "@$key" \
    -name "fastapi dash agent" -webSocket \
    -workDir /home/jenkins-agent/agent
)
```

**Permanent setup.** In a second root Bash terminal, use a trusted, reviewed checkout. Inspect `ops/jenkins-fastapi.service` before installing. The live unit used a literal local URL. The repository template instead reads the URL from agent.env. The following block prepares that file and stops if configuration exists.

```bash
(
  set -eu
  test "$(id -u)" = 0
  test -f ops/jenkins-fastapi.service
  test ! -e /etc/systemd/system/jenkins-fastapi.service
  test ! -e /etc/jenkins-fastapi
  test -r /home/jenkins-agent/agent/agent.jar
  curl -fsS http://127.0.0.1:8090/login -o /dev/null
  umask 077
  read -rsp 'Node secret: ' secret </dev/tty
  echo
  test -n "$secret"
  install -d -m 700 /etc/jenkins-fastapi
  printf '%s' "$secret" > /etc/jenkins-fastapi/secret
  echo 'JENKINS_URL=http://127.0.0.1:8090/' > /etc/jenkins-fastapi/agent.env
  install -m 644 ops/jenkins-fastapi.service /etc/systemd/system/
  systemd-analyze verify /etc/systemd/system/jenkins-fastapi.service
  systemctl daemon-reload
  echo READY
)
```

Only after READY and when no build is running, press Ctrl+C in the manual agent terminal. Continue in the root terminal in section 5.

## 5. Verify the service and create both jobs

**Root terminal.** On a new installation, start the service after stopping the manual agent. For an existing installation use the status checks only.

```bash
systemctl enable --now jenkins-fastapi.service
systemctl is-enabled jenkins-fastapi.service
systemctl is-active jenkins-fastapi.service
journalctl -u jenkins-fastapi.service -n 30 --no-pager
runuser -u jenkins-agent -- docker ps
runuser -u jenkins-agent -- docker compose version
```

Expect `enabled`, `active`, `WebSocket connection open` and `Connected`. Confirm the node is online in Jenkins and can accept a build. An active Java process alone cannot prove a successful connection. The service runs as the agent account, loads its credential through systemd and retries after 10 seconds if it exits.

### A. Original CI job

1. From Dashboard > New Item, enter `fastapi-cicd`, choose Pipeline and click OK. If it exists, inspect its settings without changing them.
2. Under Pipeline select Pipeline script from SCM, then Git. Enter `https://github.com/mahendranathdev/git-devops-lab.git` and choose `github-jenkins`.
3. Set Branch Specifier to `*/main` and Script Path to `Jenkinsfile`. Save and click Build Now once.
4. Open the build number > Console Output. Check the revision, agent name, Python version, dependency install, test count and final status.

### B. Separate deployment job

1. Dashboard > New Item > `fastapi-docker-cicd`. Choose Duplicate Item or Copy from. Select `fastapi-cicd` and click OK.
2. Under Pipeline > Branches to build, replace the entire Branch Specifier with `*/fastapi-agent-docker-lab`. Keep the repository, credential and script path. Save.
3. Click Build Now once to load the parameters. Leave `DEPLOY_LAB` off if shown. Confirm tests passed and the deploy stage was skipped.
4. Inspect the checkout revision in the console. The label `python312` chooses the worker. The node name identifies the machine that actually ran the build.

**Why two jobs?** The main job remains a CI baseline. The lab branch adds a default-off deployment parameter and disables concurrent builds of the same job.

## 6. Deploy and independently verify FastAPI

**Before deployment.** Run these checks on the worker. An existing container using port 18080 may already be this project. Identify it before proceeding. Leave unrelated services running.

```bash
ss -lnt 'sport = :18080'
docker ps --format '{{.Names}}  {{.Ports}}'
docker compose -p fastapi-issue-lab -f ops/compose.yaml config --quiet
```

The original check showed healthy services on ports 18082 and 18083 and no listener on 18080. The Compose project name is `fastapi-issue-lab`. Using a different name can create another volume or cause a port conflict.

**Deploy in Jenkins.** Open fastapi-docker-cicd > Build with Parameters. Select DEPLOY_LAB and click Build once. The pipeline repeats the tests. After they pass it builds the image, starts the service and waits up to 90 seconds for health. Inspect the deploy stage to confirm it actually ran.

**What Jenkins executes.** For reference only, the following command changes the deployment. Do not repeat it after a successful build. The Dockerfile uses Python 3.12 slim and runs Uvicorn as the unprivileged api user.

```bash
docker compose -p fastapi-issue-lab -f ops/compose.yaml \
  up -d --build --wait --wait-timeout 90
```

**Independent check.** In a shell on the worker, use the following read-only checks. The second command tests the published host port. The Compose health check runs inside the container on port 8000.

```bash
docker ps --filter name=fastapi-issue-lab
curl -fsS --max-time 5 http://127.0.0.1:18080/
```

Expected body for GET / (the operator confirmed OK)

```json
{"status":"ok"}
```

**If the check fails**, capture evidence from the correct project before changing anything. Review logs locally and redact credentials or private data before sharing.

```bash
docker compose -p fastapi-issue-lab -f ops/compose.yaml ps -a
docker compose -p fastapi-issue-lab -f ops/compose.yaml logs --tail 60 api
```

A failed check does not restore the previous container. Preserve the volume. Do not run global cleanup commands or remove volumes to troubleshoot an HTTP failure.

## 7. Automate tests and prove the trigger

**Why polling?** The original Jenkins UI used HTTP on an IP address. The lab switched to outbound SCM polling before saving a GitHub webhook. A future webhook should use a trusted HTTPS endpoint and signature verification. Polling does not secure a public HTTP admin login.

### Optional exercise with Poll SCM

1. Open fastapi-docker-cicd > Configuration > Triggers. Clear GitHub hook trigger for GITScm polling. Leave Build periodically off.
2. Select Poll SCM and paste the entire schedule below. Save. This setting lives in the Jenkins job configuration.
3. Open Git Polling Log on the job page. The first check may take a few minutes. Jenkins chooses the minute offset. There is no countdown on the Nodes page.

```text
H/5 * * * *
```

**No changes** means Jenkins checked the branch and found nothing new. A new build is expected only after a change. In the lab, the README update `2915ed5` served as the test commit.

### Repeat the experiment when needed

Use a clean checkout of the lab branch. Make a useful documentation edit, inspect the diff and stage only that file. Do not push if there are other staged changes, a different branch, or no intended edit.

```bash
git branch --show-current
git status --short
git diff -- README.md
git add README.md
git diff --cached
```

After reviewing the change, run the next two commands once.

```bash
git commit -m "Document the latest FastAPI lab verification"
git push origin fastapi-agent-docker-lab
```

Wait for polling without clicking Build Now. In Console Output look for an SCM trigger, the matching checked-out commit, seven passing tests, a skipped deployment and a successful finish. A green result on a manual run does not prove polling worked.

**Finish the exercise.** Clear Poll SCM in Triggers and save. This leaves the worker and app running.

### Evidence to keep for an interview

Record the commit, trigger, build number, worker, test count, deployment parameter and health result. Remove private addresses, credentials and unrelated container names from screenshots. Explain why one build just tests and the second can replace the running service.

## 8. Troubleshooting record

### Failed build #1 and Python selection

The dashboard showed a failed first build. Its complete console error was unavailable, so the original cause is unconfirmed. Commit `7a921ae` changed `agent any` to the `python312` label and switched the version and virtual environment commands from generic python3 to /bin/python3.12. A later run on fastapi dash agent reported Python 3.12.16 and seven passing tests. If this recurs, open the failed build itself and locate the first failing command.

### Red cross, missing metrics or closed SSH session

The node page showed a red cross, N/A and stale readings. Check the timestamp, refresh the node and read its offline reason. A red cross alone cannot prove a disk failure. A foreground agent may exit on SSH disconnect. We moved it to systemd, confirmed Connected and ran a successful job. Check the journal before trying to launch another agent.

### Agent account was refused sudo

The shell was already running as jenkins-agent. Running sudo again from that account failed. Check the identity and current directory first. Use a separate administrator login for systemd work. Keep sudo privileges off the agent account.

```bash
whoami
pwd
find /home/jenkins-agent -type f -name agent.jar
ls -lh /home/jenkins-agent/agent/agent.jar
```

### Error: Unable to access jarfile agent.jar

The working directory was `/home/jenkins-agent`. The readable JAR was one directory deeper at `/home/jenkins-agent/agent/agent.jar`. Java failed before authentication. Using the absolute path in section 4 fixed the launch. No new password or replacement JAR was needed.

### Git and Python warnings during successful CI

**Selected Git installation does not exist. Using Default** and **recommended git tool is NONE** appeared before checkout. Git 2.52.1 still fetched the requested revision. If needed, check Git on the worker and match Manage Jenkins > Tools to an installed executable. A successful fetch is evidence that credentials worked on that run.

**StarletteDeprecationWarning** concerned TestClient using httpx. The suite passed. Test a compatible client upgrade separately and rerun the suite before editing pins. The pip update notice was informational. Neither warning established the cause of build #1.

## 9. Recovery notes and reference links

### Other issues encountered during setup

**No Build with Parameters button.** The duplicated job first showed Build Now. Run the correct branch once to load its Jenkinsfile, then reopen the job. If the button is still missing, check the branch, script path and parameter declaration.

**Polling has not run yet.** This appeared just after saving. Wait for a scheduled check and refresh Git Polling Log. If it stays empty across two intervals, verify the job is enabled, the full schedule was saved and the initial checkout succeeded. Check the polling log for authentication errors. Compare the branch and revision before pushing another change.

### Contingency checks for future failures

These are diagnostic procedures, not additional incidents confirmed in the lab.

**Docker permission denied.** Check the service account, socket group and active session below. Docker access already worked in the recorded run. Avoid opening the socket to everyone. If approved group membership changed, restart only the idle agent service and recheck.

```bash
id jenkins-agent
ls -l /var/run/docker.sock
runuser -u jenkins-agent -- docker ps
systemctl show jenkins-fastapi -p MainPID -p NRestarts
journalctl -u jenkins-fastapi -n 30 --no-pager
```

**Service active but disconnected.** Verify the controller URL from the agent host, the exact node name including spaces and whether another session holds the node. Check for missing agent.env or credential paths when using the template. Never print the secret. If startup failed during handoff, stop the failed service before using the foreground recovery command.

**Release fails after container replacement.** Save logs, identify the last successful deployed revision and check data compatibility. Back up important data. On a clean branch revert the offending change through review, let CI pass and rerun the parameterized deployment. Repeat the HTTP check. This is a manual recovery plan. The lab does not provide automatic rollback or guaranteed zero downtime.

### Reference material

- [Jenkins controller in Docker](https://www.jenkins.io/doc/book/installing/docker/)
- [Jenkins agents](https://www.jenkins.io/doc/book/using/using-agents/)
- [Pipeline syntax and polling](https://www.jenkins.io/doc/book/pipeline/syntax/)
- [Docker Engine packages for RHEL](https://docs.docker.com/engine/install/rhel/)
- [Docker group privileges](https://docs.docker.com/engine/install/linux-postinstall/)
- [GitHub webhook safety](https://docs.github.com/en/webhooks/using-webhooks/best-practices-for-using-webhooks)
