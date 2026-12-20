# Docker Day 1 | Run the FastAPI issue tracker

## 01  |  What happens when you run Docker?

Goal for 35 minutes • Build the issue tracker, confirm that it responds, and prove that a saved issue survives replacement of the container. Use a dedicated Linux lab machine and synthetic data only.

```mermaid
flowchart LR
 A[Dockerfile.lab] --> B[BuildKit] --> C[Image] --> D[Container] --> E[FastAPI] --> F[JSON volume]
```

### How the parts fit together

A Dockerfile is a recipe. The builder creates an image containing the Python runtime, dependencies and application code. An image is a template. A container is an instance with its own writable layer and a life cycle. A stopped container still exists.

The Docker CLI sends requests to the Docker daemon selected by your context. Compose reads a YAML file and manages related containers, networks and volumes as a project. Linux namespaces isolate views of resources such as processes and networks. Cgroups account for usage and can enforce limits. Linux containers on the same Linux host share its kernel.

### Read the project before running it

From the root of git-devops-lab, check the Docker context and confirm it points to your local lab. Stop if it targets a production machine. Use Bash, Docker Engine, Compose v2 with --wait support, curl and Python 3.

```bash
pwd
docker context show
docker version
docker compose version
cat Dockerfile.lab
cat Dockerfile.lab.dockerignore
cat compose.lab.yaml
```

Dockerfile.lab starts with python:3.12-slim. WORKDIR selects /app. COPY puts requirements before application code so changing issue_api.py can reuse the dependency layer. RUN installs packages at build time. USER selects UID and GID 10001. CMD starts Uvicorn when the container runs.

EXPOSE 8000 documents the intended port. Compose publishes the port separately. The app listens on all interfaces inside the container, while the host binding is limited to the lab machine's loopback address.

## 02  |  Build, start and verify

### Step 1 • Create a separate Compose project

Use one Bash terminal for all exercises. The dc function passes each argument to Compose and selects a dedicated project. Keep this project separate from the disposable Jenkins lab. If day01study is already in use, choose a fresh project name.

```bash
export LAB_PORT=18081 LAB_TAG=day01study
dc() {
  docker compose -p day01study -f compose.lab.yaml "$@"
}
dc config -q
dc ps -a
```

A valid configuration normally produces no output from config -q. If the project already contains unfamiliar containers, stop. An empty project should show no container rows.

### Step 2 • Build the image and start the API

```bash
dc up -d --build --wait --wait-timeout 90
dc ps
dc images
dc exec -T api id
dc port api 8000
```

Expected • The api service is running and healthy. The process uses UID 10001. The port mapping shows 127.0.0.1:18081. If startup fails, go to section 04. The first build needs access to the base image and packages.

### Step 3 • Check the application from the host

```bash
URL="http://127.0.0.1:${LAB_PORT}/api/v1/issues"
curl -fsS -o /dev/null -w 'HTTP %{http_code}\n' "$URL"
dc logs --tail 20 api
```

Expect HTTP 200. Compose checks the root path inside the container on port 8000. Your curl request tests the issue-list route through the published host port. If one passes and the other fails, you have narrowed the problem.

### Explain it aloud

Why can I open port 18081 on the host when the application listens on 8000? Compose maps host loopback port 18081 to container port 8000. The Dockerfile alone does not publish a port.

## 03  |  Prove that data survives replacement

### Step 4 • Create one synthetic issue

The API stores data at /home/lab/.fastapi-study/issues.json. Compose mounts a named volume called issues at that directory. Keep one worker and one replica because this lab uses a local JSON file.

```bash
before=$(dc ps -q api)
payload='{"title":"Docker Day 1","description":"Test volume persistence"}'
result=$(curl -fsS -X POST "$URL" -H 'Content-Type: application/json' \
  --data "$payload")
printf '%s\n' "$result"
issue_id=$(printf '%s' "$result" | python3 -c \
  'import json,sys; print(json.load(sys.stdin)["id"])')
echo "$issue_id"
```

The endpoint returns HTTP 201 on success. Check for a real issue ID before proceeding. If the request fails or the ID is empty, stop and inspect logs.

### Step 5 • Replace the container and read the same ID

```bash
dc up -d --force-recreate --wait --wait-timeout 90 api
after=$(dc ps -q api)
printf 'Old %s\nNew %s\n' "$before" "$after"
curl -fsS "$URL/${issue_id:?missing issue ID}"
docker inspect "$after" --format '{{json .Mounts}}'
```

Pass when both container IDs are nonempty and different, and the retrieved issue has the original ID and title. A restart alone does not prove persistence across replacement. Check the mount destination in the inspect output.

### Step 6 • Shut down safely

```bash
dc down
docker volume ls --filter label=com.docker.compose.project=day01study
```

The project containers and default network are removed. The named volume remains. Avoid the -v option when you want to keep data. Repeating step 2 with the same project name reattaches it. Persistence does not replace a backup.

## 04  |  Troubleshoot by symptom

### Docker client works but the server does not answer

```bash
docker context show
docker version
systemctl is-active docker
```

Check the server section and error message. The systemctl example assumes a system-wide Docker Engine on Linux. A wrong context, stopped daemon and socket permission problem need different fixes. Never make the Docker socket world-writable.

### Port already allocated

```bash
ss -ltn 'sport = :18081'
docker ps --format '{{.Names}} {{.Ports}}'
```

Identify the owner. Leave other services alone. If 18082 is free, set export LAB_PORT=18082 in this lab shell and repeat steps 2 and 3, including the URL assignment.

### Container exited or is unhealthy

```bash
dc ps -a
dc logs --tail 60 api
cid=$(dc ps -a -q api)
docker inspect "${cid:?no api container}" --format '{{json .State}}'
```

Check exit code, OOMKilled, traceback and health output. If the container never existed, look at build output instead. If it runs but writes fail, compare its identity and the mounted directory owner.

```bash
dc exec -T api id
dc exec -T api ls -ld /home/lab/.fastapi-study
```

Avoid recursive permission changes. In production, preserve evidence, assess impact and confirm the service owner before changing permissions or restarting services.

### Healthy but the issue is missing

Compare the Compose project name, volume name, mount destination and saved ID. A different project can create an empty volume. Do not delete volumes while investigating. Confirm recovery by retrieving the original ID through the host URL.

## 05  |  Interview practice

### Fundamentals

1. What is an image? A packaged filesystem and runtime configuration for creating containers.
2. What is a container? An instance of an image with runtime state and a writable layer.
3. What does the daemon do? It manages Docker objects and handles requests from clients.
4. Why use Compose? It defines services, networks and volumes in a repeatable project.
5. How does a container differ from a VM? A Linux container shares the host kernel. A VM has a guest kernel.
6. What do namespaces provide? Isolated views of resources such as process IDs and network interfaces.
7. What do cgroups provide? Usage accounting and control of resources such as memory and CPU.
8. Why copy requirements first? Code edits can reuse the cached dependency installation.
9. RUN versus CMD? RUN executes during image build. CMD supplies the default runtime command.
10. Why use a non-root user? It limits process privileges and makes ownership problems visible.

### Production scenarios

11. Does EXPOSE publish a port? No. Publish it with a runtime mapping such as Compose ports.
12. Why bind to 127.0.0.1 here? The exercise only needs access from the local lab machine.
13. Why can healthy still mean a broken API? The health probe checks only one route from inside.
14. What does HTTP 422 suggest here? Check the submitted JSON and validation rules.
15. Why is a restart a weak storage test? It keeps the same container and writable layer.
16. What survives a normal Compose down? Named volumes and built images normally remain.
17. Why did a new project show no issues? Its project-scoped volume may be different.
18. How do you diagnose exit 137? Check OOMKilled and host events. SIGKILL alone does not prove OOM.
19. Why avoid scaling this app yet? Independent processes can overwrite concurrent JSON updates.
20. What proves the deployment works? Check health, the HTTP route and data after replacement.

### References

- [Docker Compose up](https://docs.docker.com/reference/cli/docker/compose/up/)
- [Docker Compose down](https://docs.docker.com/reference/cli/docker/compose/down/)
- [Docker lab files in git-devops-lab](https://github.com/mahendranathdev/git-devops-lab)
