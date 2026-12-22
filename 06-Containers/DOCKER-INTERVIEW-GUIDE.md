# Docker interview guide
## 01   |   Virtual machines and containers

What does "virtual OS" mean? Usually it means the guest operating system installed inside a virtual machine. A hypervisor such as KVM presents virtual CPUs, memory, disks and network adapters. The guest boots its own kernel, loads drivers and starts system services. A virtual disk alone is only storage.

With Linux containers, Docker starts isolated processes on a running Linux kernel. An Ubuntu image can supply Ubuntu libraries and tools while the kernel comes from a Rocky Linux host. On Docker Desktop the Linux kernel often belongs to a VM. A VM can itself host many containers.

```mermaid
flowchart TB
 A[Hypervisor] --> B[Guest kernel A] --> C[Application A]
 A --> D[Guest kernel B] --> E[Application B]
 F[One Linux kernel] --> G[Container A]
 F --> H[Container B]
```

### Choose the boundary

A VM is useful when you need an independent kernel, an OS boot sequence or a separate machine boundary. For example, practice a kernel upgrade in a disposable VM. Containers suit repeatable application releases. For example, test two FastAPI versions with different Python dependencies on one VM. Startup time and memory use depend on the workload.

### Prove the difference in a Linux lab

Use a dedicated local Docker Engine with permission to pull images. Check the target before any exercise. Stop if the daemon is remote or shared.

```bash
docker context show
docker version
uname -r
cat /etc/os-release
docker run --rm alpine:3.22 uname -r
docker run --rm alpine:3.22 cat /etc/os-release
```

Compare the kernel releases and distribution names. Matching kernels and different user spaces are expected on a native Rocky Linux host. The two short-lived containers disappear on exit. The pulled image remains.

### Explain it in an interview

"I use a VM when I need a separate kernel. I use a container when I want to ship an application and its user-space dependencies together. For our issue tracker, Docker runs Uvicorn as a process on the Linux VM."

## 02   |   From a Dockerfile to a running process

### Build

The build context is the set of files available to the builder. In the command below, the final dot means the repository root. The -f flag picks the recipe. Dockerfile.lab.dockerignore filters the context. Review it before building so credentials and unrelated files stay out.

```bash
cat Dockerfile.lab.dockerignore
docker build -f Dockerfile.lab -t issue-api-lab:practice .
docker image inspect issue-api-lab:practice --format '{{.Config.User}}'
docker image history issue-api-lab:practice
```

BuildKit evaluates instructions and can reuse cached results. Filesystem changes form read-only layers. Configuration such as the default user and command is also part of the image. History helps explain the build. Avoid sharing raw history if earlier builds might have included secrets.

```mermaid
flowchart LR
 A[Dockerfile and context] --> B[BuildKit] --> C[Image] --> D[Container]
 D --> E[Named volume]
```

### Distribute

A registry stores images in repositories. In issue-api-lab:practice, practice is a movable tag. A digest identifies specific content. Record the selected platform and digest for repeatable deployments. Pulling a newer tag leaves existing containers on their original image until replacement.

### Run

The CLI calls the Docker daemon. For a typical Linux Engine, containerd manages the task and an OCI runtime such as runc sets up isolation and starts the process. Namespaces control visibility. Control groups account for and limit resources. The main process determines container lifetime.

```bash
docker run --rm issue-api-lab:practice id
docker run --rm issue-api-lab:practice python -V
```

Both commands override the default CMD in this image. Expect UID 10001 and Python 3.12 respectively. An immediate successful exit is correct for these one-off commands.

### Store state

Each container gets its own writable layer. Stopping keeps it. Removing the container discards it. A named volume has an independent lifecycle. A bind mount exposes a particular host path. Either can hide files already present at the mount point. A tmpfs mount is temporary memory-backed storage.

## 03   |   Read the actual Dockerfile

From Dockerfile.lab in the repository root. Follow the instructions in order and predict which work repeats after a source edit.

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

### Base and environment

FROM selects a Python user space. The slim variant has fewer bundled utilities. ENV disables bytecode files, makes Python output appear promptly in logs and sets the home directory. Never store passwords in ENV or ARG. Use build secret mounts for build credentials.

### Build and ownership

The first RUN creates a group, a user and a writable data directory. The chained commands stop on failure. WORKDIR sets the default directory used by later relative destinations and by the app.

COPY puts the dependency list in /app. The second RUN installs dependencies. The pip flag controls pip's own cache. Docker can still reuse the completed build layer. The next COPY adds only the application. Change issue_api.py and the dependency step can stay cached.

### Runtime

USER selects the numeric identity. A pre-existing volume may have different ownership. EXPOSE documents port 8000. CMD uses exec form to launch Python directly. Uvicorn loads the object app from issue_api.py and listens on all container interfaces. Compose controls host access.

### Other instructions worth knowing

ENTRYPOINT sets the executable and CMD can supply default arguments. ARG supplies build parameters. LABEL records metadata. ADD can extract local tar archives. Prefer COPY for ordinary files. HEALTHCHECK defines a probe. A second FROM starts another stage, where COPY --from=builder can bring in only the finished artifact.

## 04   |   Build and test the issue tracker

Run from the repository root in one Bash session on a local study VM. Use Docker Engine, Compose v2 with --wait, curl and Python 3. This exercise uses a new project and synthetic data. Check for existing resources before starting.

```bash
export LAB_PORT=18083 LAB_TAG=interviewlab
study_compose() {
  docker compose -p interviewlab -f compose.lab.yaml "$@"
}
docker context show
docker compose version
study_compose config -q
study_compose ps -a
docker volume ls --filter name=interviewlab
ss -ltn 'sport = :18083'
```

Stop on validation errors or if the project, volume or port is already in use. The Compose file builds from Dockerfile.lab and publishes only on host loopback. The issues volume mounts at /home/lab/.fastapi-study.

```bash
study_compose up -d --build --wait --wait-timeout 90
study_compose ps
study_compose port api 8000
study_compose exec -T api id
base="http://127.0.0.1:$LAB_PORT"
curl -fsS -o /dev/null -w 'HTTP %{http_code}\n' "$base/api/v1/issues"
cid=$(study_compose ps -q api)
docker inspect -f '{{.State.Health.Status}}' "${cid:?API missing}"
```

Expect healthy, 127.0.0.1:18083, UID 10001 and HTTP 200. The probe requests / inside the container. The host request checks the published route separately.

Record the current ID with echo "$cid" before continuing.

### Test persistence without touching the issue database

```bash
study_compose exec -T api sh -c 'echo check > "$HOME/.fastapi-study/probe"'
study_compose up -d --force-recreate --wait --wait-timeout 90 api
study_compose ps -q api
study_compose exec -T api cat /home/lab/.fastapi-study/probe
```

Compare the new ID to the old value in $cid. The marker should still say check. This proves mount persistence only. For a real create and retrieve test, follow DOCKER-DAY-01.md in its own project. Refresh the ID now.

```bash
cid=$(study_compose ps -q api)
```

## 05   |   Troubleshoot before restarting

Use the study_compose function from page 4. For production, confirm the target, incident window and impact first. Save relevant evidence privately and redact customer data. Keep restart, rebuild and cleanup operations out of the initial investigation.

```bash
study_compose ps -a
study_compose logs --since 15m --tail 100 api
cid=$(study_compose ps -a -q api)
docker inspect -f '{{json .State}}' "${cid:?No API container}"
docker inspect -f '{{.RestartCount}}' "$cid"
docker inspect -f '{{range .Mounts}}{{.Name}} {{.Destination}}{{end}}' "$cid"
```

### No container exists

Check docker version for the Server section. On a local system-wide Engine, check systemctl is-active docker and journalctl -u docker --since "15 min ago". If the daemon works, review Compose validation, pull failures and the first failed build instruction. A socket permission error needs authorized access. Never make the socket world-writable.

### Exited or restarting

Read the first exception. For ModuleNotFoundError compare the installed requirements, import name and working directory. For exit 137 correlate OOMKilled with kernel events, memory limits and monitoring. A forced stop can also send SIGKILL. Verify a fix with steady restart count and a successful request.

### Running but unhealthy, or healthy with failed requests

```bash
docker inspect -f '{{json .State.Health}}' "$cid"
study_compose port api 8000
curl -i --max-time 5 "$base/api/v1/issues"
```

Probe failures point to the internal route, startup time or missing utilities. If the probe passes but curl fails, compare the host port and Uvicorn bind address. A 422 points toward request validation. A 500 calls for the matching application traceback.

### Missing data or permission denied

Compare the actual volume and project with the last working deployment. Check id and directory ownership inside the service. On SELinux hosts check recent AVC denials before changing labels. Preserve the original volume. Verify recovery using a known issue ID.

## 06   |   Networking, recovery and cleanup

### Follow a request

A host client contacts 127.0.0.1:18083. Docker forwards traffic to container port 8000. A peer on the Compose network uses api:8000 directly. Inside a normal peer container, localhost points back to that peer. A remote laptop cannot reach a host loopback binding directly.

```bash
docker network inspect interviewlab_default --format '{{json .Containers}}'
docker run --rm --network interviewlab_default alpine:3.22 \
  wget -qO- http://api:8000/api/v1/issues
```

Expect JSON from the temporary peer. If name resolution fails, compare network membership. If the name resolves but the connection is refused, check the process and listening port. If only the host path fails, inspect the mapping.

### Disk full or slow writes

```bash
df -h
df -i
docker system df -v
docker stats --no-stream
docker inspect -f '{{.HostConfig.LogConfig.Type}}' "$cid"
```

Distinguish exhausted bytes from exhausted inodes. Docker usage alone may miss large logs or bind mounts. Compare disk latency, log growth and application traffic over time. Apply reviewed retention controls and verify free space. Avoid deleting files inside Docker's data directory.

### Rollback rehearsal

Record the working image ID, Compose configuration version, volume and a test issue ID before any change. In an incident compare the first failure time with deployment events. Restore the approved image and compatible configuration only after checking storage compatibility. Verify health, a real request, the test ID and error rates. Reverting an image cannot undo a data migration.

### Finish only the isolated exercise

```bash
study_compose exec -T api rm -f /home/lab/.fastapi-study/probe
study_compose down
docker volume inspect interviewlab_issues --format '{{.Name}}'
```

The project network and containers disappear. The named volume stays. Do not add -v if data matters. A backup is useful only after you have tested restoration into separate storage.

## 07   |   Command reference • containers and images

These are individual examples. Use a disposable local lab and run only the command you need. Sample names refer to temporary resources. Check docker --help and docker container --help for the complete command set installed on your host.

```bash
docker context ls                     # Identify the active target
docker info                           # Engine, storage and runtime details
docker pull alpine:3.22               # Fetch an image
docker image ls --digests             # Show tags, IDs and digests
docker image inspect alpine:3.22      # Inspect image metadata
docker history alpine:3.22            # Review build history
docker tag alpine:3.22 study-os:v1    # Add another local reference
docker save -o study.tar study-os:v1  # Archive the image and its layers
docker load -i study.tar              # Import a saved image
docker create --name demo study-os:v1 sleep 600  # Create without starting
docker start demo                     # Start the existing container
docker ps                             # Running containers
docker ps -a                          # Include stopped containers
docker top demo                       # Show processes
docker exec -it demo sh               # Open a new shell, exit to leave
docker logs --tail 30 demo            # sleep normally produces no logs
docker stats --no-stream demo         # One resource snapshot
docker inspect demo                   # Full metadata, possibly sensitive
docker diff demo                      # Changes to the writable layer
docker cp demo:/etc/os-release ./study-release.txt  # Copy a file out
docker pause demo                     # Freeze processes in this lab
docker unpause demo                   # Resume execution
docker restart demo                   # Stop and start the same container
docker stop -t 15 demo                # Allow time for graceful exit
docker wait demo                      # Report the exit code
docker rm demo                        # Remove the stopped lab container
docker image rm study-os:v1           # Remove the extra reference
```

### Pick the right command

run combines creation and start. Use -d for background operation, -i to keep input open and -t for a terminal. exec starts another process in a running container. attach connects to the main process streams and can forward signals. Prefer exec for an independent shell. Minimal images may lack sh.

docker save keeps image metadata. docker export produces a container filesystem archive without mounted volume contents. Neither is a database backup.

## 08   |   Command reference • projects and delivery

Use the page 4 session while its project is running. These are alternatives, not a script. The study_compose function supplies docker compose -p interviewlab -f compose.lab.yaml. Use docker compose --help to check supported subcommands.

```bash
docker compose ls                     # List projects
study_compose config --services       # Resolve service names
study_compose build api               # Build without starting
study_compose up -d api               # Reconcile and start
study_compose images                  # Images used by project containers
study_compose ps -a                   # Include failed services
study_compose logs -f --tail 50 api   # Follow until Ctrl+C
study_compose exec -T api id          # Run without a terminal
study_compose run --rm api python -V  # Separate one-off container
study_compose restart api             # Existing config is retained
study_compose stop api                # Preserve container
study_compose start api               # Resume stopped service
docker port "$cid"                    # List published ports
docker network ls                     # Identify networks
docker network inspect interviewlab_default
docker volume ls                      # Identify persistent storage
docker volume inspect interviewlab_issues
docker events --since 10m --until 1s  # Recent daemon events
docker system df                       # Summarize space usage
docker buildx ls                       # Available builders
docker buildx du                      # Inspect builder cache usage
```

### Disposable resource examples

```bash
docker network create study-net
docker volume create study-data
docker run --rm --network study-net --memory 128m --cpus 0.5 \
  --mount type=volume,src=study-data,dst=/data alpine:3.22 df -h /data
docker network rm study-net
```

Use fresh names. The empty study-data volume remains. docker volume rm study-data permanently deletes it if unused. Confirm ownership and contents first. Avoid broad prune commands.

### Registry workflow

For an approved private registry, replace REGISTRY/team/app:v1 with your destination. Use docker login REGISTRY, docker tag issue-api-lab:practice REGISTRY/team/app:v1 and docker push REGISTRY/team/app:v1. Verify the digest, then docker logout REGISTRY. Never publish company images to an unapproved namespace.

## 09   |   Interview practice   /   01 to 05

### 1. What is an image?

An image packages read-only filesystem layers and defaults such as USER and CMD. The same image can create multiple containers with different ports or environment settings.

### 2. What is a container?

A container is an instance of an image with its own runtime settings and writable layer. Even after its process exits, you can inspect the stopped container until removal.

### 3. What does the daemon do?

The daemon receives API requests and manages containers, networks, images and volumes. If docker version shows only the client, investigate the target and daemon connection.

### 4. Why use Compose?

Compose describes related resources in YAML. Here one file records how to build the API, publish its port, check health and reconnect its storage.

### 5. How does a container differ from a VM?

A VM boots a guest kernel on virtual hardware. A Linux container runs processes on an existing kernel. Use a VM to test boot changes and containers to test app builds.


## 10   |   Interview practice   /   06 to 10

### 6. What do namespaces provide?

Namespaces isolate views of resources. PID namespaces separate process numbering, network namespaces separate interfaces and routes, and mount namespaces separate mount views.

### 7. What do cgroups provide?

Cgroups account for and constrain resources. For example, --cpus 0.5 gives a CPU time budget. It does not reserve a dedicated physical core.

### 8. Why copy requirements first?

Copying dependency files before application code keeps the install step reusable when only source changes. Changing requirements invalidates the dependent install step.

### 9. RUN versus CMD?

RUN executes during the build, for example to install packages. CMD defines the default runtime command. Passing id to docker run replaces this lab's CMD.

### 10. Why use a non-root user?

A non-root process has fewer privileges if the app misbehaves. Check UID 10001 can write to the data mount while the source code stays protected.


## 11   |   Interview practice   /   11 to 15

### 11. Does EXPOSE publish a port?

No. EXPOSE records the intended container port. Compose ports or docker run -p 127.0.0.1:18083:8000 creates a host mapping.

### 12. Why bind to 127.0.0.1 here?

The lab only needs local host access. Uvicorn listens on 0.0.0.0 inside its namespace so forwarded traffic can reach it. Host loopback limits the published endpoint.

### 13. Why can healthy still mean a broken API?

The probe reads / internally. It can pass while another route fails or the host port is wrong. Test the actual URL from the affected client's network.

### 14. What does HTTP 422 suggest here?

FastAPI may have rejected the request during validation. Read detail.loc in the response and compare the body, types and required fields with the API schema.

### 15. Why is a restart a weak storage test?

Restarting preserves the writable layer. Recreate the container, check that its ID changed and retrieve the same issue to show the data lives independently.


## 12   |   Interview practice   /   16 to 20

### 16. What survives a normal Compose down?

Named volumes and built images normally remain. Compose removes managed service containers and project networks. External resources have separate ownership.

### 17. Why did a new project show no issues?

Compose commonly prefixes volumes with the project name. Compare actual mounts with the original deployment before assuming the data was deleted.

### 18. How do you diagnose exit 137?

137 commonly means SIGKILL. Check State.OOMKilled, kernel logs and memory trends. Also check whether a stop timed out or someone forced termination.

### 19. Why avoid scaling this app yet?

Two writers can read the same JSON state and overwrite one another's updates. Use transactional storage and test simultaneous writes before adding replicas.

### 20. What proves the deployment works?

Check the intended image and identity, health status and published route. Create a synthetic issue, replace the container and retrieve that same ID. Review logs for errors.


## 13   |   Interview practice   /   21 to 25

### 21. What does latest mean?

It is a conventional tag. Publishers decide when to move it. Record a digest to reproduce the exact image content across deployments.

### 22. Why does a running service still use old code after pull?

Pull updates local image references. Compare the container image ID to the new one and recreate the service through the deployment process.

### 23. How do CMD and ENTRYPOINT interact?

With exec-form ENTRYPOINT, CMD supplies default arguments. Runtime arguments replace CMD. Use --entrypoint to deliberately replace the executable.

### 24. How does a multi-stage build help?

Compile in a builder stage and copy only the required outputs into the runtime stage. Confirm the final stage contains all necessary libraries.

### 25. Why can COPY fail when a file exists?

Sources are resolved against the build context. Check the final build argument, case-sensitive spelling and ignore rules before changing the Dockerfile.


## 14   |   Interview practice   /   26 to 30

### 26. What happens when PID 1 exits?

The container stops. Keep the main server in the foreground. A background service launched by a shell that exits will not keep the container alive.

### 27. How do you stop gracefully?

Docker sends the configured stop signal, normally SIGTERM, then SIGKILL after the timeout. Ensure the main process handles signals and drains requests in time.

### 28. Why does exec fail on an exited service?

There is no running container process to join. Read logs and inspect state first. A separate debug container will not automatically have the failed writable layer.

### 29. Why is docker logs empty?

The app may log to a file, buffer output or use a logging driver without local reads. Check the configured driver and destination before assuming no requests arrived.

### 30. What is the difference between an image and a registry?

An image is the packaged release. A registry distributes images. A repository within it groups tags such as team/api:v1 and team/api:v2.


## 15   |   Interview practice   /   31 to 35

### 31. Why does localhost fail between services?

Each normally has its own network namespace. Use the service DNS name and internal port on a shared network, such as http://api:8000.

### 32. What causes a port allocation error?

Another listener or published container may own the host port. Identify it with ss and docker ps. Choose a free lab port without interrupting its owner.

### 33. Volume or bind mount?

Use a named volume for Docker-managed data. Use a read-only bind mount for an existing host configuration file. Check the host path on the daemon machine.

### 34. Why did files disappear after mounting a directory?

The mount hides the underlying image directory. Inspect mounts and compare against a temporary container from the same image without that mount.

### 35. Does unhealthy automatically restart Docker containers?

Standalone Docker restart policies act on exits. A failing probe changes health status while the process can remain running. Inspect probe output and dependencies.


## 16   |   Interview practice   /   36 to 40

### 36. Does depends_on guarantee database readiness?

Simple ordering only starts the dependency first. Use a meaningful health check with service_healthy and implement application retries for later interruptions.

### 37. What if the container hits its CPU limit?

It may be throttled while the host still has capacity. Compare latency and cgroup cpu.stat throttling counters over the same interval before adjusting limits.

### 38. How would you investigate an exec format error?

Compare image and host architectures first. For startup scripts check the interpreter line, line endings and executable permission. Validate a corrected build on the target.

### 39. How do you keep secrets out of images?

Exclude local secret files from the context. Use build secret mounts and runtime secret injection. Rotate exposed values because deleting a file later can leave earlier layers intact.

### 40. How do you recover a failed deployment?

Preserve logs and inspect changes. Confirm schema compatibility, restore an approved image and configuration, then verify the user workflow and error rate before closing the incident.

### Official references

https://docs.docker.com/reference/cli/docker/

https://docs.docker.com/reference/dockerfile/

https://docs.docker.com/compose/how-tos/networking/

https://docs.docker.com/engine/storage/volumes/

https://docs.docker.com/get-started/docker-concepts/the-basics/what-is-a-container/
