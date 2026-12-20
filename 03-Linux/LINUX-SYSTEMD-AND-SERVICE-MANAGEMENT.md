# Topic 6 | Systemd and service management

[Previous lesson · Disk management and LVM](LINUX-DISK-MANAGEMENT-AND-LVM.md) · Rocky Linux 9 and RHEL 9 · 90 minutes

Nginx worked yesterday. After a reboot its status says **disabled** and **inactive (dead)**. What does each word tell you? By the end of the lesson you should be able to diagnose that incident, create a disk check, investigate a failed command and schedule the check every five minutes.

[Commands](#service-commands) · [Unit files](#unit-files) · [Disk check](#lab-1-create-a-disk-check) · [Logs](#journalctl) · [Recovery](#lab-2-diagnose-a-failed-command) · [Timers](#lab-3-schedule-the-check) · [Troubleshooting](#production-troubleshooting) · [20 interview answers](#interview-practice)

> Use a practice VM for service changes. The exercises create their own units. Stopping SSH, DNS, Docker or a web server on a live host can interrupt users. The Apache and Nginx examples are separate scenarios, not steps to run in sequence.

## Boot and PID 1

On a typical Rocky Linux host, **systemd** is the system and service manager running as PID 1. The kernel starts the initial userspace process. Early userspace prepares the real root filesystem, and the host manager brings up the requested units. Independent jobs can run in parallel.

```mermaid
flowchart TD
    A["Power on"] --> B["BIOS or UEFI"]
    B --> C["GRUB bootloader"]
    C --> D["Kernel and initramfs"]
    D --> E["Host systemd · PID 1"]
    E --> F["Local mounts"]
    E --> G["Networking"]
    E --> H["Journal"]
    F --> I["Application needing storage and network"]
    G --> I
    I -->|Logs| H
```

```bash
ps -p 1 -o pid,ppid,comm,args
cat /proc/1/comm
systemctl --version
systemctl status --no-pager
```

Expect `systemd` as the process name on the lab VM. A container may run the application itself as PID 1. If the system manager is unavailable there, use a full Linux VM for these labs.

## Architecture and components

```mermaid
flowchart TD
    A["Administrator"] --> B["systemctl"]
    B --> C["systemd"]
    C --> D["Service units"]
    C --> E["Mount units"]
    C --> F["Timer units"]
    F -->|Trigger| D
    D --> G["Apache or DNS process"]
    G -->|Journal output| H["systemd-journald"]
    H --> I["Journal files"]
    J["journalctl"] -->|Reads| I
```

Systemd coordinates startup, shutdown, dependency ordering, recovery and resource tracking through control groups. Journald collects messages. Some applications also keep separate log files.

| Tool | What to use it for |
| --- | --- |
| `systemctl` | Inspect or change unit state |
| `journalctl` | Read journal entries by unit, time, boot or priority |
| `systemd-analyze` | Check unit syntax and boot timings |
| `hostnamectl`, `timedatectl`, `loginctl` | Inspect hostname, clock and login sessions |
| `systemd-cgls`, `systemd-cgtop` | Inspect control group hierarchy and resource consumption |

Common service names on Rocky Linux include Apache `httpd`, Nginx `nginx`, BIND `named`, DNS forwarder `dnsmasq`, SSH `sshd`, Docker `docker`, Nagios `nagios`, MariaDB `mariadb` and firewall manager `firewalld`. Verify the installed names on your machine.

## Unit types

A unit is a resource managed by systemd. The suffix tells you what it represents.

| Type | Example | Purpose |
| --- | --- | --- |
| Service | `httpd.service` | Run an application or task |
| Socket | `docker.socket` | Listen for connections and activate a service |
| Target | `multi-user.target` | Group units or establish a synchronization point |
| Mount | `data.mount` | Mount a filesystem at `/data` |
| Automount | `data.automount` | Trigger a mount on access |
| Timer | `backup.timer` | Schedule a unit |
| Path | `backup.path` | Respond to filesystem changes |
| Swap | `dev-zram0.swap` | Manage swap |
| Device | `dev-sda.device` | Represent a kernel device |
| Slice | `system.slice` | Group units for resource management |
| Scope | `session-2.scope` | Track processes created externally |

```bash
systemctl list-units
systemctl list-units --type=service --all
systemctl list-unit-files --type=service
systemctl list-units --type=service --state=running
systemctl --failed
systemctl list-timers --all
```

`list-units` reports units the manager has loaded. Adding `--all` includes inactive loaded units. `list-unit-files` lists installed definitions and their enablement states. A service can be installed without currently being loaded.

## Service commands

Treat **current state** and **automatic activation** as two separate questions. For service names, systemctl usually accepts `httpd` as shorthand for `httpd.service`.

| Command | Effect |
| --- | --- |
| `sudo systemctl start httpd` | Start now. Leave enablement unchanged. |
| `sudo systemctl stop httpd` | Stop now. Another trigger could start it later. |
| `sudo systemctl restart httpd` | Stop and start, or start if inactive. The main PID usually changes. |
| `sudo systemctl reload httpd` | Ask a running service to reread its application configuration if supported. |
| `sudo systemctl enable httpd` | Create the configured activation links, usually for boot. |
| `sudo systemctl disable httpd` | Remove enablement links. A running process can keep running. |
| `sudo systemctl enable --now httpd` | Enable and start. |
| `sudo systemctl disable --now httpd` | Disable and stop. |
| `systemctl status httpd` | Show current state and recent messages. |
| `systemctl is-active httpd` | Check runtime state. |
| `systemctl is-enabled httpd` | Check enablement. |
| `systemctl is-failed httpd` | Check for failure. |

### Read a status report

```text
● httpd.service - The Apache HTTP Server
     Loaded: loaded (/usr/lib/systemd/system/httpd.service; enabled; preset: disabled)
     Active: active (running)
   Main PID: 2450 (httpd)
      Tasks: 213
     Memory: 45.6M
        CPU: 2.531s
     CGroup: /system.slice/httpd.service
```

The unit definition loaded successfully. The administrator enabled this service even though the distribution preset says disabled. PID 2450 is the main process. Tasks includes threads. Memory is accounted usage, CPU is accumulated CPU time, and CGroup identifies the group containing the service processes.

```mermaid
stateDiagram-v2
    [*] --> Inactive
    Inactive --> Activating : Start
    Activating --> Active : Success
    Activating --> Failed : Startup error
    Active --> Reloading : Reload
    Reloading --> Active : Success
    Active --> Deactivating : Stop
    Deactivating --> Inactive
    Active --> Failed : Unexpected failure
    Failed --> Activating : Retry
```

- `active (running)` means the service is running. Check its actual application response too.
- `active (exited)` can mean a completed task remains logically active.
- `inactive (dead)` means no active service. This is normal after many successful oneshot tasks.
- `failed` records an error. Inspect the exit status and journal before clearing it.
- `activating`, `deactivating` and `reloading` describe work in progress.

### Disable versus mask

Disabling removes startup links. A dependency, socket or manual start can still activate the service. A mask blocks activation through systemd. Neither operation alone stops an already running process. These examples use a placeholder for a noncritical, package-provided lab unit.

```bash
sudo systemctl mask SERVICE_NAME.service
sudo systemctl unmask SERVICE_NAME.service
```

Avoid masking critical services. A local unit already occupying the mask path under `/etc/systemd/system` can prevent mask creation. Do not delete that file to force a mask.

## Unit files

The following diagram shows precedence among three common directories for a system unit with the same name. Drop-in files can further modify the selected definition. User-level units commonly live under `~/.config/systemd/user/` and use `systemctl --user`.

```mermaid
flowchart TD
    A{"Unit in /etc/systemd/system?"} -->|Yes| B["Administrator definition"]
    A -->|No| C{"Unit in /run/systemd/system?"}
    C -->|Yes| D["Temporary runtime definition"]
    C -->|No| E["Package file in /usr/lib/systemd/system"]
    B --> F["Apply relevant drop-ins"]
    D --> F
    E --> F
```

```bash
systemctl cat httpd
systemctl show httpd -p FragmentPath -p DropInPaths
systemctl show httpd -p MainPID
systemctl show httpd
systemctl list-dependencies httpd
systemctl list-dependencies --reverse httpd
```

Use `cat` to see the files on disk and `show` for manager properties. A manual edit may still need a manager reload. Prefer `sudo systemctl edit httpd` for a local override so package updates leave your changes intact.

### Anatomy of a service

Here is an illustrative foreground Python application. It requires a real account called `devops`, the application directory, readable code and the right Python dependencies.

```ini
[Unit]
Description=My DevOps Application
After=network.target

[Service]
Type=simple
User=devops
WorkingDirectory=/opt/myapp
ExecStart=/usr/bin/python3 /opt/myapp/app.py
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

| Section | Directive | What it controls |
| --- | --- | --- |
| Unit | `Description=` | Name shown to administrators |
| Unit | `After=` and `Before=` | Ordering when both jobs are scheduled |
| Unit | `Requires=` and `Wants=` | Stronger and weaker activation dependencies |
| Unit | `RequiresMountsFor=/data` | Pull in and order the mounts needed to reach a path |
| Service | `Type=` | How systemd decides startup is complete |
| Service | `User=` and `Group=` | Identity running the application |
| Service | `WorkingDirectory=` | Initial working directory |
| Service | `ExecStartPre=`, `ExecStart=`, `ExecStartPost=` | Preparation, main command and post-start steps |
| Service | `ExecStop=` and `ExecReload=` | Custom shutdown and reload actions |
| Service | `Restart=` and `RestartSec=` | Restart conditions and retry delay |
| Service | `Environment=` and `EnvironmentFile=` | Environment settings and external configuration. Keep secrets out of published units. |
| Service | `TimeoutStartSec=` and `TimeoutStopSec=` | Startup and shutdown time limits |
| Install | `WantedBy=multi-user.target` | When enabled, the target gains a link that pulls in this service |

**Ordering example.** Combine `Requires=mariadb.service` with `After=mariadb.service` when you need a local database service started first. An ordering rule alone does not request activation. `After=network.target` does not guarantee an assigned IP address or a reachable remote database. Applications should handle temporary connection failures.

**Connection to LVM.** If a program writes to a dedicated mount at `/data`, configure the actual mount and use `RequiresMountsFor=/data`. Confirm the intended source with `findmnt -M /data`. Otherwise the application may fill the root filesystem when the mount is missing.

### Service types

| Type | Startup behavior |
| --- | --- |
| `simple` | A foreground process. The manager can proceed before the program has executed successfully. |
| `exec` | Wait for the program to execute successfully. The application may still be initializing. |
| `forking` | A traditional daemon forks and its parent exits. A PID file can help identify the main process. |
| `oneshot` | Wait for a finite command to finish, such as a backup or disk check. |
| `notify` | A compatible program sends a readiness notification. |
| `dbus` | Startup completes when the expected bus name is acquired. |
| `idle` | Defer execution briefly until queued jobs are dispatched, often for console output. |

### Reload the correct configuration

| Change | Action |
| --- | --- |
| Nginx application configuration | `sudo nginx -t && sudo systemctl reload nginx` |
| Manually created, edited or deleted a unit or drop-in | `sudo systemctl daemon-reload` |
| Changed a running application's ExecStart | Reload systemd, then restart the affected service when appropriate. |
| Edited `/etc/fstab` | Validate with `sudo findmnt --verify --verbose`, then reload systemd. Verify the mount separately. |

`daemon-reload` rereads unit definitions, reruns generators and rebuilds the dependency tree. It leaves the running application in place. Application reload support depends on the service.

## Lab 1 Create a disk check

Use a Rocky Linux VM with sudo. First run `systemctl cat devops-check.service devops-check.timer`. Missing units are expected. If either name already exists, use another pair of names throughout the labs to preserve existing work.

### 1. Create the service

```bash
sudo vi /etc/systemd/system/devops-check.service
```

Save the following content. In vi, press `i` to insert, then Escape and `:wq` followed by Enter to save.

```ini
[Unit]
Description=DevOps lab disk check

[Service]
Type=oneshot
ExecStart=/usr/bin/df -hT /
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
```

### 2. Validate, load and start

```bash
sudo systemd-analyze verify /etc/systemd/system/devops-check.service
sudo systemctl daemon-reload
sudo systemctl start devops-check
systemctl status devops-check --no-pager
sudo journalctl -u devops-check -b --no-pager
```

Resolve validation errors before starting. Look for a disk usage row in the journal and `active (exited)` in status. The command printed a report and finished. `RemainAfterExit=yes` keeps the unit active after that successful exit. It is a point-in-time reading, not continuous monitoring.

### 3. Enable at boot and run again

```bash
sudo systemctl enable devops-check
systemctl is-enabled devops-check
sudo systemctl restart devops-check
sudo journalctl -u devops-check -n 20 --no-pager
```

Expect `enabled`. Starting an already active oneshot again normally does nothing. Restarting gives you a fresh disk report. Compare timestamps in the journal.

## Automatic recovery

For a long-running application, consider these settings in the corresponding sections. Keep the disk-check unit separate.

```ini
[Unit]
StartLimitIntervalSec=60
StartLimitBurst=5

[Service]
Restart=on-failure
RestartSec=5
```

```mermaid
flowchart TD
    A["Application running"] --> B["Unexpected exit"]
    B --> C{"Does restart policy match?"}
    C -->|No| D["Inspect result and logs"]
    C -->|Yes| E["Wait five seconds"]
    E --> F{"Start limit reached?"}
    F -->|Yes| D
    F -->|No| G["Attempt startup"]
    G -->|Success| A
    G -->|Failure| C
```

| Restart policy | Typical trigger |
| --- | --- |
| `no` | No automatic restart |
| `always` | Clean or unsuccessful exit, subject to manager rules |
| `on-failure` | Nonzero exit, abnormal termination, timeout or watchdog failure |
| `on-success` | Clean exit |
| `on-abnormal` | Abnormal signal, timeout or watchdog failure |
| `on-abort` | Uncaught signal outside the clean exit set |
| `on-watchdog` | Watchdog timeout |

An intentional `systemctl stop` normally suppresses automatic restart. The rate limit above permits five starts within a 60-second interval. Repeated attempts can exhaust that allowance. `Type=oneshot` does not accept `Restart=always` or `Restart=on-success`.

## Journalctl

| Command | Purpose |
| --- | --- |
| `journalctl` | Read accessible entries. Press q to exit the pager. |
| `journalctl -xe` | Jump to the end and include available explanatory text. |
| `journalctl -f` | Follow new entries. Press Ctrl+C to finish. |
| `journalctl -n 50` | Read the most recent 50 entries. |
| `journalctl -b` and `journalctl -b -1` | Current boot and previous retained boot |
| `journalctl -k` | Kernel messages for the current boot by default |
| `journalctl -p err` | Errors and higher-severity entries |
| `journalctl -u httpd` | Messages associated with Apache |
| `journalctl --disk-usage` | Journal storage consumption |
| `journalctl --list-boots` | Retained boot history |

### Examples for monitoring, web and DNS servers

Run the relevant line. Some services write detailed logs outside the journal. A missing entry may mean limited access, application-specific logging or expired retention.

```bash
sudo journalctl -u httpd -n 100 --no-pager
sudo journalctl -u named -n 100 --no-pager
sudo journalctl -u docker -n 100 --no-pager
sudo journalctl -u nagios -n 100 --no-pager
sudo journalctl -u sshd --since '1 hour ago'
sudo journalctl -p err --since today
sudo journalctl --since '10 minutes ago'
sudo journalctl -b _PID=2450
sudo journalctl -u sshd --since today | grep -i 'failed password'
sudo journalctl -u dnsmasq -f
```

Replace 2450 with the PID you observed. PIDs can be reused, so include a time window when investigating an old event.

## Lab 2 Diagnose a failed command

1. Edit only `/etc/systemd/system/devops-check.service`. Replace its ExecStart line with `ExecStart=/usr/bin/false`. The program deliberately exits with status 1.
2. Run the following commands one at a time. The restart should fail. Read the evidence before clearing anything.

```bash
sudo systemctl daemon-reload
sudo systemctl restart devops-check
systemctl status devops-check --no-pager -l
systemctl --failed
systemctl show devops-check -p Result -p ExecMainStatus
sudo journalctl -u devops-check -b -n 30 --no-pager
```

3. Look for `Result=exit-code` and `ExecMainStatus=1`. A valid unit file can still run a command that fails.
4. Restore `ExecStart=/usr/bin/df -hT /` and save the file. Run the recovery sequence.

```bash
sudo systemd-analyze verify /etc/systemd/system/devops-check.service
sudo systemctl daemon-reload
sudo systemctl reset-failed devops-check
sudo systemctl start devops-check
systemctl status devops-check --no-pager
sudo journalctl -u devops-check -n 10 --no-pager
```

Confirm a fresh disk report and `active (exited)`. Clearing a failure resets recorded state and rate-limit counters. Correcting the executable fixed the problem.

## Lab 3 Schedule the check

A timer activates a unit when its schedule is due. A recurring timer normally skips starting an already active service. That is why we change the oneshot behavior from Lab 1.

| Feature | Cron | Systemd timer |
| --- | --- | --- |
| Calendar schedules | Supported | `OnCalendar=` |
| Relative to boot | Typically `@reboot` plus other logic | `OnBootSec=` |
| Logs | Depends on cron, mail and output settings | Standard service output normally goes to the journal |
| Missed jobs | Usually requires additional tooling | `Persistent=true` can catch up a missed calendar activation |
| Dependencies and status | Usually handled in scripts | Unit dependencies, service status and timer history |

### 1. Switch from direct boot activation to timer activation

```bash
sudo systemctl disable --now devops-check.service
sudo vi /etc/systemd/system/devops-check.service
```

Remove `RemainAfterExit=yes` and save. Keep `Type=oneshot`. Create the timer using `sudo vi /etc/systemd/system/devops-check.timer`.

```ini
[Unit]
Description=Run disk check every five minutes

[Timer]
OnBootSec=2min
OnUnitActiveSec=5min
Unit=devops-check.service

[Install]
WantedBy=timers.target
```

### 2. Activate and verify

```bash
sudo systemd-analyze verify /etc/systemd/system/devops-check.service /etc/systemd/system/devops-check.timer
sudo systemctl daemon-reload
sudo systemctl enable --now devops-check.timer
systemctl list-timers --all devops-check.timer
systemctl status devops-check.timer --no-pager
sudo journalctl -u devops-check.service -b -n 30 --no-pager
```

The first run is scheduled two minutes after boot. If that time has passed, activation can happen immediately. Later runs are scheduled five minutes after the previous activation, subject to timer accuracy. Check the NEXT and LAST columns, then compare journal timestamps after two runs. Expect the timer to wait while the completed service is `inactive (dead)` between runs. Inspect `systemctl show devops-check -p Result` to distinguish success from failure.

### 3. Optional cleanup

If you created these exact files for this exercise and no longer want the schedule, stop the timer first. Remove only the two lab files.

```bash
sudo systemctl disable --now devops-check.timer
sudo systemctl stop devops-check.service
sudo rm -- /etc/systemd/system/devops-check.timer /etc/systemd/system/devops-check.service
sudo systemctl daemon-reload
systemctl list-timers --all devops-check.timer
```

## Targets and runlevels

A target groups related units or provides a synchronization point. This simplified diagram shows the normal server and graphical paths. The graphical target also pulls in the multi-user environment.

```mermaid
flowchart TD
    A["sysinit.target"] --> B["basic.target"]
    B --> C["Server services"]
    B --> D["Other multi-user units"]
    C --> E["multi-user.target"]
    D --> E
    E --> F["graphical.target"]
    G["Display manager"] --> F
```

| SysV runlevel | Common RHEL target | Use |
| --- | --- | --- |
| 0 | `poweroff.target` | Power off |
| 1 | `rescue.target` | Rescue shell and basic services |
| 2, 3, 4 | `multi-user.target` | Multi-user environment without a required desktop |
| 5 | `graphical.target` | Graphical login |
| 6 | `reboot.target` | Reboot |

```bash
systemctl get-default
systemctl list-units --type=target
systemctl list-dependencies multi-user.target
```

On a practice VM, record the original default. Choose `sudo systemctl set-default multi-user.target` for server startup or `sudo systemctl set-default graphical.target` for an installed desktop. These commands change the default for future boots. Restore the original target when finished.

## Boot performance

```bash
systemd-analyze
systemd-analyze blame
systemd-analyze blame | head -10
systemd-analyze critical-chain
systemd-analyze plot > boot.svg
```

Start with overall times, such as 3.2 seconds for the kernel plus 18.5 seconds in userspace. Compare slow units against the critical chain and open `boot.svg` in a browser to see which jobs overlapped. Units run in parallel, so adding the durations in `blame` gives a misleading total. Check the journal for the dependency that delayed the target.

## Production troubleshooting

### Incident 1. Apache dashboard unavailable

```mermaid
flowchart TD
    A["Dashboard unavailable"] --> B{"Is httpd running?"}
    B -->|No| C["Read status and journal"]
    C --> D["Check syntax, permissions and resources"]
    B -->|Yes| E["Check listener and HTTP response"]
    E --> F{"Works locally?"}
    F -->|Yes| G["Check DNS, proxy and network path"]
    F -->|No| D
    D --> H["Correct the cause"]
    G --> H
    H --> I["Retest from affected client"]
```

Start with diagnostic commands. Check the first specific error near the incident time.

```bash
systemctl status httpd --no-pager -l
sudo journalctl -u httpd -b -n 100 --no-pager
sudo httpd -t
sudo ss -lntp | grep -E ':(80|443)[[:space:]]'
df -h
df -i
free -h
systemctl cat httpd
curl -I http://localhost
```

| Evidence | Next check |
| --- | --- |
| Syntax error | Inspect the reported file and line, correct the change, then rerun `httpd -t`. |
| Address already in use | Identify the owner with `ss`. Confirm which service should listen there. |
| Permission denied | Check service identity, path permissions, SELinux labels and audit events. |
| No space left | Check both space and inodes on the failing path. See [Topic 4](LINUX-FILESYSTEMS-AND-INODES.md). |
| Process killed unexpectedly | Check kernel logs, memory pressure and service limits. See [Topic 3](LINUX-MEMORY-MANAGEMENT.md). |
| Local response works, remote request fails | Test the real hostname, TLS, reverse proxy, DNS, firewall and routing from an affected client. |

After correcting the cause, use an approved reload for a supported configuration change or start a stopped service. If a restart is needed, plan for its impact. For example, `sudo httpd -t && sudo systemctl restart httpd`. Then check `systemctl is-active httpd`, the expected HTTP response and the monitoring alert. A successful localhost request alone may hit a different virtual host.

### Incident 2. The service keeps restarting

```bash
systemctl show httpd -p NRestarts -p Restart
systemctl show httpd -p Result -p ExecMainStatus
sudo journalctl -u httpd -b -n 100 --no-pager
sudo journalctl -k -b -p warning --no-pager | tail -50
```

Look for the first failure before the retries. Common causes include an invalid configuration, missing binary or environment file, permission error, port conflict, memory exhaustion, dependency failure or full filesystem. Record the restart count and see whether it continues to grow.

### Incident 3. Start request repeated too quickly

`start-limit-hit` means systemd has refused another start because of the rate limit. Save the journal evidence and correct the original problem. When the service is ready for another attempt, run the following for the affected unit.

```bash
sudo systemctl reset-failed httpd
sudo systemctl start httpd
systemctl status httpd --no-pager
sudo journalctl -u httpd -b -n 20 --no-pager
```

Watch the application long enough to confirm the failure has stopped recurring.

## Interview practice

Speak each answer aloud, then expand the question to compare your explanation.

<details>
<summary><strong>1. What is systemd?</strong></summary>

It is a Linux system and service manager. It organizes userspace startup, activates units, tracks processes, handles dependencies and coordinates shutdown.

</details>

<details>
<summary><strong>2. Why is systemd PID 1?</strong></summary>

On a typical Rocky Linux host it takes the role of the initial userspace process. It coordinates the system throughout its lifetime and reaps orphaned descendants that are adopted by PID 1. I check with `ps -p 1 -o pid,comm`.

</details>

<details>
<summary><strong>3. What is the difference between systemd and systemctl?</strong></summary>

Systemd manages units. I use the systemctl command-line client to ask the manager for status or request a change.

</details>

<details>
<summary><strong>4. What is a daemon?</strong></summary>

A daemon is a process providing a background service, such as sshd, httpd, named or dockerd. A daemon managed by systemd can run in the foreground of its service.

</details>

<details>
<summary><strong>5. What is the difference between start and enable?</strong></summary>

Start activates a service now. Enable sets up automatic activation through its installation links, usually at boot. A running service can be disabled and an enabled service can be stopped.

</details>

<details>
<summary><strong>6. How do you start and enable a service using one command?</strong></summary>

For Nginx I use `sudo systemctl enable --now nginx`. I check both `systemctl is-active nginx` and `systemctl is-enabled nginx`.

</details>

<details>
<summary><strong>7. What is the difference between reload and restart?</strong></summary>

Reload asks a running service to reread its configuration if supported. Restart stops and starts it. I validate the application configuration first and consider the impact on connections.

</details>

<details>
<summary><strong>8. What is daemon-reload?</strong></summary>

`sudo systemctl daemon-reload` makes the manager reread unit definitions, rerun generators and rebuild its dependency tree. I use it after manual unit edits, then apply the change to the affected service as needed.

</details>

<details>
<summary><strong>9. How do you check failed services?</strong></summary>

`systemctl --failed` lists failed units. To restrict the output to services I use `systemctl --failed --type=service`, then inspect the journal for a specific unit.

</details>

<details>
<summary><strong>10. How do you check whether a service is running?</strong></summary>

I start with `systemctl is-active nginx`, then check `systemctl status nginx` for the running substate. For a web server I also test the expected endpoint. An active oneshot may already have exited.

</details>

<details>
<summary><strong>11. Where do you create a custom systemd service?</strong></summary>

For a system-wide unit I use `/etc/systemd/system/myapp.service`. For a personal unit I use `~/.config/systemd/user/` and manage it with `systemctl --user`.

</details>

<details>
<summary><strong>12. What are the three main sections of a service file?</strong></summary>

`[Unit]` describes the service and dependencies. `[Service]` defines how it runs. `[Install]` describes the links created during enablement.

</details>

<details>
<summary><strong>13. What is the difference between After and Requires?</strong></summary>

`After=` specifies ordering if both jobs are scheduled. `Requires=` pulls in a required unit. I combine `Requires=mariadb.service` and `After=mariadb.service` when the local database service must start first.

</details>

<details>
<summary><strong>14. How do you automatically restart a failed application?</strong></summary>

For a long-running application I set `Restart=on-failure` and `RestartSec=5` under `[Service]`. I configure reasonable start limits and monitor the failure count.

</details>

<details>
<summary><strong>15. What is the difference between mask and disable?</strong></summary>

Disable removes enablement links. A disabled service can still start manually or through dependencies. A mask blocks activation through systemd until unmasked.

</details>

<details>
<summary><strong>16. How do you check the previous boot logs?</strong></summary>

I use `sudo journalctl --list-boots` to check retention, then `sudo journalctl -b -1`. I add `-u nginx` if I need a particular service.

</details>

<details>
<summary><strong>17. How do you find which service is slowing down Linux boot?</strong></summary>

I compare `systemd-analyze blame` with `systemd-analyze critical-chain` and check timestamps in the journal. A slow service might run in parallel without delaying the target.

</details>

<details>
<summary><strong>18. What does active (exited) mean?</strong></summary>

The command finished, but the unit remains logically active. A successful `Type=oneshot` service with `RemainAfterExit=yes` is a common example.

</details>

<details>
<summary><strong>19. What is a systemd timer?</strong></summary>

A timer schedules activation of another unit using calendar or relative time. I check `systemctl list-timers --all` for scheduling and the service journal for execution results.

</details>

<details>
<summary><strong>20. How would you troubleshoot a production service failure?</strong></summary>

I confirm the impact and capture status and journal entries before restarting. I validate configuration, dependencies, listeners, permissions, disk and memory. After correcting the cause I apply the least disruptive appropriate change, test from an affected client and confirm the alert clears.

</details>

## Mock interview: Nginx after reboot

Nginx worked yesterday. Today the unit is loaded, disabled and inactive. What might have happened, and how would you restore service and configure it for future boots?

<details>
<summary>Show the diagnosis and commands</summary>

It may have been started manually without enablement. Disabled and inactive describe the present state. I check the current boot journal for evidence of a failed start or intentional stop before deciding what to change.

```bash
systemctl status nginx --no-pager -l
sudo journalctl -b -u nginx --no-pager
sudo nginx -t
```

If the configuration passes and the host should serve Nginx at boot, I enable it and start it now.

```bash
sudo systemctl enable --now nginx
systemctl is-enabled nginx
systemctl is-active nginx
curl -I http://localhost
```

I expect enabled and active. I then test the correct virtual host from the affected client and confirm monitoring recovers.

</details>

## Command cheat sheet

| Task | Command |
| --- | --- |
| Current health | `systemctl status httpd --no-pager -l` |
| Runtime and boot policy | `systemctl is-active httpd` and `systemctl is-enabled httpd` |
| Failed services | `systemctl --failed --type=service` |
| Loaded versus installed | `systemctl list-units --type=service` and `systemctl list-unit-files --type=service` |
| Files and properties | `systemctl cat httpd` and `systemctl show httpd` |
| Dependency tree | `systemctl list-dependencies httpd` |
| Follow or review logs | `journalctl -u httpd -f` or `journalctl -u httpd -n 50` |
| Boot comparison | `journalctl -b` and `journalctl -b -1` |
| Errors | `journalctl -p err` |
| Targets and timers | `systemctl get-default` and `systemctl list-timers --all` |
| Boot time | `systemd-analyze` and `systemd-analyze blame` |

## Study plan

| Time | Exercise | Checkpoint |
| --- | --- | --- |
| 10:30–10:45 PM | Boot and architecture | Identify PID 1 and the manager's responsibilities. |
| 10:45–11:00 PM | Service commands | Explain enabled versus active without notes. |
| 11:00–11:20 PM | Create a service | Explain active (exited). |
| 11:20–11:35 PM | Logs and troubleshooting | Find the latest disk report. |
| 11:35–11:50 PM | Failure, recovery and timer | Identify exit code 1 and verify later executions. |
| 11:50 PM–12:00 AM | Interview practice | Give the Nginx answer aloud in 30 seconds. |

For two shorter sessions, pause after the first lab. Next topic is Linux networking, starting with interfaces, addresses, routes, ports and DNS.

## References

- [Red Hat Enterprise Linux 9 · Configuring basic system settings](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/configuring_basic_system_settings/)
- [systemctl](https://man7.org/linux/man-pages/man1/systemctl.1.html) · [journalctl](https://man7.org/linux/man-pages/man1/journalctl.1.html) · [systemd-analyze](https://man7.org/linux/man-pages/man1/systemd-analyze.1.html)
- [Unit definitions](https://man7.org/linux/man-pages/man5/systemd.unit.5.html) · [Service types](https://man7.org/linux/man-pages/man5/systemd.service.5.html) · [Timer settings](https://man7.org/linux/man-pages/man5/systemd.timer.5.html)
