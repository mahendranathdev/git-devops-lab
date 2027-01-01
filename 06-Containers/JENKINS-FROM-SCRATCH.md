# Jenkins from the first job to FastAPI delivery

**Mahendranath Prasannan | Beginner workshop | Rocky Linux and Docker**

## 1. What does Jenkins do?

Jenkins is an automation server. Give it a repository, a set of steps and a way to start. It finds a worker, runs those steps and records which revision ran, what each command printed and whether it succeeded.

### Follow one change through the lab

Imagine changing a validation rule in the issue tracker. A build checks out the revision and runs seven tests. A failing validation test stops the pipeline before Docker replaces the running application. A passing test run on its own leaves the existing container in place.

**Continuous integration (CI)** checks changes with repeatable builds and tests. We demonstrated automatic CI using Poll SCM. At the end of the exercise we switched off polling. Start builds manually while that setting remains off.

**Continuous delivery** keeps a tested release ready for a person to deploy. In this lab you select DEPLOY_LAB before starting a build. Jenkins checks out the current revision and tests it again. The branch may have advanced since the earlier test, so compare the commit IDs.

**Continuous deployment** sends every eligible successful change to its target automatically. The lab deliberately keeps the deployment decision with the operator.

### Learn the screen names

**Job** means a saved definition such as fastapi-docker-cicd. **Build** means one numbered run of that job. Open its Console Output for the detailed record.

**Pipeline** describes all the work for one run. A **stage** groups related work such as Run Tests. A **step** performs an action such as running a shell command. The **Jenkinsfile** stores that definition in Git.

**SCM** means source control management. Here Git tracks changes and GitHub hosts the repository. A **trigger** determines when a build starts. A **parameter** supplies a value for one build.

**First exercise.** Open Dashboard > fastapi-docker-cicd > a completed build > Console Output. Find the build cause, revision, worker, test count and final result. Then find the deployment stage. Can you tell whether it ran or was skipped?

## 2. Find the controller, node and agent

### Where does the command actually run?

**Controller.** The Jenkins UI and scheduler run in a container named jenkins. Host port 8090 maps to its internal port 8080. The controller stores job configuration and history. Its own built-in node is separate from the worker used here.

**Node.** A node is Jenkins's record of a machine that can run work. Go to Dashboard > Manage Jenkins > Nodes. In this lab the machine is the Rocky Linux host. Creating a node record does not install the worker process.

**Agent.** The Java process connects the worker to the controller. On this host systemd runs it as the Linux user jenkins-agent. It uses WebSocket, so the local URL works because the controller port is published on this same host.

**Executor.** One executor is one slot for work. A busy executor can leave another build queued even when the node is online. A **workspace** is the directory Jenkins allocates for the job's files. Use pwd on the worker to identify it.

### Add a node on a fresh installation

1. Open Manage Jenkins > Nodes > New Node. Enter `fastapi dash agent` with spaces, select Permanent Agent and click Create or OK. On the existing installation, open that node instead of creating a duplicate.
2. Set executors to 1 and Remote root directory to `/home/jenkins-agent/agent`. This directory must be writable by the worker account.
3. Enter `python312` under Labels. The label selects a machine. It does not install Python. For a dedicated worker choose the usage option that accepts matching labeled jobs.
4. Choose Launch agent by connecting it to the controller. Select WebSocket if offered and save. Open the node for its launch instructions. Keep the node secret private.
5. Follow sections 3 and 4 of the companion runbook to install the JAR and service. Return to Nodes, refresh and confirm the agent is online.

**Quick distinction.** To change a worker, use Manage Jenkins > Nodes. To change which branch a job checks out, use Dashboard > job > Configure > Pipeline. To see a failure, open the numbered build.

### How Jenkins assigns the build

```mermaid
flowchart TD
    A[Operator starts job] --> B[Jenkins controller]
    G[GitHub Jenkinsfile] --> B
    B -->|python312| C[Rocky Linux agent]
    C --> D[Checkout and test]
    D -->|Tests pass and DEPLOY_LAB is true| E[Compose and check API]
    D -->|Tests pass and DEPLOY_LAB is false| F[Finish CI]
```

## 3. Write a first pipeline

Use a separate practice job to learn the syntax without editing either existing job. This first example runs a few checks and does not deploy anything.

1. Dashboard > New Item > enter `jenkins-first-check` > Pipeline > OK.
2. Under Pipeline choose Pipeline script. Paste the complete example into Script, save and click Build Now. Use only a trusted worker with the python312 label.
3. Open the numbered build > Console Output. Expect the agent account, the workspace path and Python 3.12. A queued build needs an online matching executor.

```groovy
pipeline {
    agent { label 'python312' }
    stages {
        stage('Identify worker') {
            steps {
                sh 'whoami'
                sh 'pwd'
            }
        }
        stage('Check Python') {
            steps {
                sh '/bin/python3.12 --version'
            }
        }
    }
    post {
        success { echo 'Worker checks passed' }
        failure { echo 'Open Console Output and find the first error' }
    }
}
```

### Read the syntax from the outside in

**pipeline** encloses a Declarative Pipeline. **agent** requests a worker. **stages** holds the ordered stages. Each **stage** has a display name and **steps**. **sh** runs a command on the allocated Linux worker. A nonzero exit normally fails the step. **post** handles outcomes after execution.

**Practice.** In this disposable job only, add `sh 'exit 1'` after pwd. Run it once. Observe the failure message and the skipped Python stage. Remove that line and verify the next build passes. Leave the application jobs untouched.

## 4. Put the pipeline in Git and run tests

For a real project, store a file named `Jenkinsfile` at the repository root. The filename has a capital J and no extension. The repository already contains it. Use the following complete CI example in a sandbox checkout for practice.

```groovy
pipeline {
    agent { label 'python312' }
    stages {
        stage('Check Environment') {
            steps { sh '/bin/python3.12 --version' }
        }
        stage('Install Dependencies') {
            steps {
                sh '''
                    /bin/python3.12 -m venv .venv
                    .venv/bin/python -m pip install -r fastapi-requirements.txt
                '''
            }
        }
        stage('Run Tests') {
            steps { sh '.venv/bin/python -m unittest -v test_issue_api' }
        }
    }
}
```

### Connect GitHub to Jenkins

1. Use the original fastapi-cicd job or create it on a fresh installation. Select Pipeline script from SCM, then Git. SCM supplies the source for the default checkout on this agent.
2. Enter the repository URL and choose the saved `github-jenkins` credential. Use branch `*/main` for the original job and Script Path `Jenkinsfile`. Save and build.
3. Confirm Console Output shows checkout of the intended commit, the python312 worker, the Python version and seven passing tests. A missing Jenkinsfile usually calls for checking the selected branch and case-sensitive path first.

**Why use .venv/bin/python?** Each sh step can start a new shell. Direct paths keep installation and tests on the same interpreter without depending on activation from a previous shell. Triple single quotes enclose a multiline shell script.

**Failure boundary.** Tests use the Python environment on the worker. They check application behavior. A separate HTTP check later verifies that the built container can answer on the expected host port.

## 5. Extend CI with a deployment choice

Open the lab branch Jenkinsfile. The excerpts below use shorter lines and an explicit check for readability. When practicing, place the first fragment directly after agent and before stages. Insert the second as the last stage inside stages. Keep the original tests before deployment.

```groovy
options { disableConcurrentBuilds() }
parameters {
    booleanParam(name: 'DEPLOY_LAB', defaultValue: false,
                 description: 'Deploy locally on the Docker agent')
}
```

```groovy
stage('Deploy and verify lab API') {
    when { expression { params.DEPLOY_LAB } }
    steps {
        sh '''
            file=ops/compose.yaml
            docker compose -p fastapi-issue-lab -f "$file" up -d --build --wait --wait-timeout 90
            .venv/bin/python -c "
import json, urllib.request as u
response = u.urlopen('http://127.0.0.1:18080/', timeout=5)
if json.load(response)['status'] != 'ok':
    raise SystemExit('Health check failed')
"
        '''
    }
}
```

**The parameter** starts false. With false, the when condition skips deployment. With true, Jenkins reaches deployment only if the previous stages passed. Restrict job access to trusted operators. Anyone who can change the pipeline could change this condition.

**Concurrency.** disableConcurrentBuilds queues overlapping runs of this job. A different job could still use the same machine, volume or port.

**Compose.** The project name groups the service and its storage. The file selects the Dockerfile and port mapping. The command rebuilds, starts in the background and waits up to 90 seconds for readiness. The Python check then reads the actual HTTP response and tests the status value.

**Two different ports.** The process listens on 8000 inside the container. The worker reaches it at 127.0.0.1 port 18080. Your laptop's loopback points to your laptop. Run the check on the worker.

**Failure after deployment.** A failed readiness check marks the build failed. The old container may already have been replaced. Collect logs and follow the recovery procedure in runbook section 9.

## 6. Repeat the project from the dashboard

### Prepare a new environment

Read the companion runbook sections 1 to 5 for package installation, controller setup, repository credentials, the worker service and the original CI job. For the existing server, use the checks below without recreating resources.

### Create the delivery job once

1. Dashboard > New Item > fastapi-docker-cicd > Duplicate Item or Copy from > fastapi-cicd > OK.
2. Under Pipeline > Branches to build replace the entire Branch Specifier with `*/fastapi-agent-docker-lab`. Keep the Git credential and script path. Save.
3. Choose Build Now for the first run. Check the branch and the test output. Once parameters appear, leave DEPLOY_LAB clear for a test-only run.
4. When you intend to deploy, choose Build with Parameters > DEPLOY_LAB > Build. Verify the deploy stage ran. From the repository root on the agent host, check the result.

```bash
docker compose -p fastapi-issue-lab -f ops/compose.yaml ps
curl -fsS --max-time 5 http://127.0.0.1:18080/
```

**Expected response** for the root endpoint is `{"status":"ok"}`. A successful health check confirms the app responds. It does not verify every API action or prove persistence after a restart.

### Start and stop automatic checks

**Enable for practice.** Under the job's Configuration > Triggers, choose Poll SCM, enter `H/5 * * * *` and save. Leave Build periodically and the GitHub hook trigger off. Make one reviewed commit on the lab branch. Check Git Polling Log, then check the build cause and commit ID.

**Stop after practice.** Clear Poll SCM and save. This is where the recorded exercise ended. It stops future scheduled checks. The controller, agent service and existing FastAPI container remain separate. A queued or running build may still complete.

**Interview summary.** I used Jenkins on a Rocky Linux worker to check out GitHub code, create a Python environment and run seven tests. I tested SCM polling, then disabled it. An explicit parameter enables Docker deployment and an HTTP check verifies the running API.

## 7. Interview practice | Jenkins fundamentals

**1. What does Jenkins automate?** It schedules jobs, allocates workers, runs repeatable steps and keeps the result and log of each run.

**2. What is the difference between a job and a build?** The job stores the configuration. Each execution produces a separate numbered build.

**3. What is the difference between a controller and an agent?** The controller coordinates work. The agent executes assigned commands in a worker environment.

**4. What does a node represent?** A node represents a machine available to Jenkins. Manage Jenkins > Nodes lists its connection state and executor capacity.

**5. Why did you use a label?** The python312 label routes work to a compatible worker. I also check the real interpreter version so a mislabeled machine fails early.

**6. What happens if every matching executor is busy?** The build waits in the queue. Check the queue reason, matching nodes and active executors before changing any settings.

**7. Why use a Jenkinsfile?** It stores the pipeline alongside the code. Git records who changed the definition and lets reviewers inspect the changes.

**8. What is the difference between Declarative and Scripted Pipeline?** Declarative Pipeline organizes work into predefined sections such as agent and stages. Scripted Pipeline uses Groovy control flow, often inside a node block.

**9. How do you handle credentials?** Keep the Git token in the Jenkins credential store. Keep the inbound agent secret in a protected host file and deliver it to the service through systemd. Do not commit either value.

**10. Why use systemd?** It can launch the worker at boot and restart it after an exit. I verify both the process state and the connection in the journal and Jenkins UI.

### Read the original references

- [Jenkins nodes and executors](https://www.jenkins.io/doc/book/managing/nodes/)
- [Writing a Jenkinsfile](https://www.jenkins.io/doc/book/pipeline/jenkinsfile/)
- [Declarative Pipeline syntax](https://www.jenkins.io/doc/book/pipeline/syntax/)

## 8. Interview practice | Explain your project

**11. How did you investigate the first failed build?** I checked the agent choice and Python path. The later run passed on the labeled worker with Python 3.12. The first failure log was missing, so I cannot prove the original cause.

**12. How did you fix the JAR error?** I compared pwd with the actual file location. The file was under the agent subdirectory. Using the absolute path fixed Java's launch.

**13. How do you tell polling from a webhook?** Polling makes Jenkins check Git on a schedule. A webhook sends an event to Jenkins. We used polling for the exercise.

**14. Why was there no new build after five minutes?** Poll SCM looks for changes. I check the polling log and compare branch revisions. With polling off I expect no scheduled check.

**15. How do you stop an unwanted deployment?** Leave DEPLOY_LAB false for CI. If a build already started, inspect its stage and any changes already made before considering cancellation.

**16. Why is Docker access sensitive?** A process controlling the host Docker daemon has extensive control over the host. Use trusted jobs on isolated workers and review pipeline changes.

**17. Why run two health checks?** The internal check tests the process in the container. The host check also verifies port publication and the response body.

**18. How do you investigate a failed release?** Check the first failed command, Compose status, container logs and the HTTP endpoint. Preserve the volume and the failed revision for diagnosis.

**19. What is the recovery plan?** Identify the known-good revision, review data compatibility, back up important data, revert through review and redeploy with the health check. Recovery is manual.

**20. What did you deliver?** A Git-backed pipeline with seven tests, a persistent worker, a tested polling option and parameter-controlled delivery to a local Docker service.

### Project files on GitHub

[Full Jenkinsfile](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/Jenkinsfile) · [Dockerfile](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/ops/Dockerfile) · [Compose](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/ops/compose.yaml) · [Agent unit](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/ops/jenkins-fastapi.service)

[Application](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/issue_api.py) · [Tests](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/test_issue_api.py) · [Dependencies](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/fastapi-requirements.txt) · [Setup and troubleshooting](https://github.com/mahendranathdev/git-devops-lab/blob/fastapi-agent-docker-lab/06-Containers/FASTAPI-JENKINS-RUNBOOK.md)
