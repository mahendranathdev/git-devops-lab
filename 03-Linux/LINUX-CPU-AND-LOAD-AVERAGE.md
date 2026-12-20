# Linux CPU usage and load average

**Scenario** • A DNS server has four logical CPUs. Its one-minute load average is 8.0, but the CPU is 75% idle. Customers report slow lookups. What would you check first?

### What the two numbers mean

**CPU utilization** describes how the CPUs spent time during a sampling interval. A busy thread can use one entire logical CPU while the other three sit idle.

**Linux load average** includes tasks running on a CPU, tasks ready to run and tasks in uninterruptible sleep, often waiting for I/O. It is a count averaged over time. A load of 8.0 does not mean 8% CPU usage.

```mermaid
flowchart TD
 A["Linux tasks"] --> B["Running or ready to run"]
 A --> C["Uninterruptible sleep"]
 A --> D["Ordinary interruptible sleep"]
 B --> E["Contributes to load"]
 C --> E
 D --> F["Excluded from load"]
```

### Read the three numbers

```bash
nproc
uptime
cat /proc/loadavg
```

Example output from uptime is **8.00, 4.20, 1.90**. The numbers represent exponentially weighted averages over roughly 1, 5 and 15 minutes. The recent average is higher, which suggests demand has risen. A single reading cannot tell you whether it is still climbing.

**Capacity check** • If all eight tasks were consistently runnable on four equally available CPUs, roughly four would have to wait. Some of those eight could instead be blocked. Check the live queue before drawing a conclusion. In containers, compare the workload's actual quota and CPU affinity with the scope of the load reading.

### Today's 20-minute plan

Spend five minutes explaining the difference between CPU usage and load. Spend ten minutes running the checks on the next page. Then take five minutes to explain the DNS incident aloud without looking at the answer.

## Read-only troubleshooting lab

### 1. Observe the queue and CPU time

```bash
uptime
nproc
vmstat 1 6
```

Read the last five rows for recent CPU percentages and rates. The first row averages those metrics since boot. Queue counts are snapshots. Repeat during the slowdown because a short sample can miss a spike.

| Field | Meaning | How to use it |
|---|---|---|
| r | Running and ready tasks | Compare sustained values with available CPUs and idle time. |
| b | Tasks blocked on I/O | Look for repeated blocking and identify the affected tasks. |
| us / sy | User and kernel CPU time | Separate application computation from kernel work. |
| id | Idle CPU time | An average can hide a single hot CPU. |
| wa | I/O wait accounting | Check device latency and blocked tasks before blaming a disk. |
| st | CPU time taken by the hypervisor | In a VM, investigate host contention if this stays elevated. |
| si / so | Swap input and output rates | Compare with available RAM and application response time. |

### 2. Find the relevant processes

```bash
ps -eo pid,ppid,stat,comm,pcpu --sort=-pcpu | head -n 11
ps -eo pid,stat,wchan:28,comm | awk 'NR == 1 || $2 ~ /^D/'
top -b -d 1 -n 2 | awk '/^top -/ {n++} n == 2 && ++row <= 15'
```

The first command ranks processes by lifetime CPU percentage. The second shows tasks in D state and their kernel wait location when visible. For live CPU activity, run **top** interactively. Press **1** for individual CPUs, **P** to sort by CPU, **H** for threads and **q** to quit. The batch example extracts the first 15 lines of the second sample.

### 3. Collect extra evidence if sysstat is installed

```bash
mpstat -P ALL 1 5
pidstat -u 1 5
iostat -xz 1 5
```

Use mpstat for individual CPUs, pidstat for per-process intervals and iostat for storage. Check later iostat reports for current device latency and queue size. If the tools are missing, continue with top, ps and vmstat.

## Work through the DNS incident

**First question** • Are queries actually slow during the alert? Compare response time, timeout rate and query volume against the usual values for the same period. Check whether the delay affects cached queries, upstream lookups or both.

### Three possible readings on a four-CPU server

| Sample observations | Likely explanation | What to check next |
|---|---|---|
| r stays near 10, b is 0, id is 1%, us is 92% | Many runnable tasks are competing for CPU. | Identify hot threads and compare CPU demand with traffic and recent changes. |
| r is 1, b stays near 7, id is 75%, several D tasks persist | Blocked work may explain the load. | Identify the blocked processes and their wait locations. Check local storage or network mounts as appropriate. |
| r is 1, b is 0, id is 75%, one CPU is fully busy | One thread or a CPU affinity limit may constrain the service. | Check per-thread CPU usage. Compare with earlier samples to explain any remaining high load. |

### Follow a process down to its threads

```bash
pid=$$
ps -L -p "$pid" -o pid,tid,psr,stat,pcpu,comm
grep '^Cpus_allowed_list:' "/proc/$pid/status"
free -h
```

The example uses your shell. Substitute the affected service PID after identifying it. TID identifies a thread. PSR shows the CPU it most recently ran on. The allowed CPU list shows affinity. A separate cgroup quota may further restrict runtime.

### Answer the opening question

“I would check whether the alert and the CPU sample cover the same time. I would compare runnable and blocked tasks in vmstat, look for D-state processes and inspect each CPU. If the blocked tasks belong to a backup job, I would check whether it shares storage with DNS and whether query latency rose at the same time.”

**Production habit** • Capture timestamps and measurements before changing anything. A high load reading by itself is insufficient reason to kill a process, restart DNS or change CPU priorities.

**Next lesson** • Disk I/O troubleshooting with iostat, device latency, queue depth and per-process I/O.

## Interview practice • Fundamentals

1. **What is a logical CPU?** A processor execution context that Linux can schedule work on. Hardware threads can share resources on one physical core.
2. **What does uptime show?** Current time, uptime, logged-in user count and the three load averages.
3. **Is load average a percentage?** No. It measures the average number of tasks in contributing states.
4. **What does load 4 mean on four CPUs?** If all contributing tasks are runnable, demand roughly matches capacity on average. Check blocking and per-CPU balance.
5. **Why can load be high with low CPU usage?** Uninterruptible tasks contribute to load. Earlier demand can also keep the average elevated after a spike.
6. **What is the difference between R and D?** R means running or runnable. D means uninterruptible sleep, often during I/O.
7. **Do sleeping tasks always count toward load?** Ordinary interruptible sleep, shown as S, does not. Uninterruptible sleep generally does.
8. **Why might a process show 200% CPU in top?** In the usual per-CPU accounting mode, two busy threads can consume about two logical CPUs.
9. **Can one busy CPU slow a four-CPU server?** Yes. A single-threaded bottleneck can cause delays even when total utilization is only 25%.
10. **Why do ps and top disagree?** ps usually reports CPU time averaged over process lifetime. Later top samples cover recent intervals.

### Speaking exercise

Explain the difference between load and CPU usage in 30 seconds using a four-CPU server. Give one example of a CPU bottleneck and one example of blocked work.

## Interview practice • Diagnosis

11. **What is the run queue?** Tasks ready to use a CPU. The r column in vmstat also includes tasks already running.
12. **How do you check individual CPUs?** Press 1 in top or use mpstat -P ALL 1 5 if available.
13. **What is system CPU time?** CPU time spent doing kernel work, such as handling system calls.
14. **What is steal time?** Time a virtual CPU loses while the hypervisor schedules other work.
15. **Does high I/O wait prove a disk is failing?** No. Examine latency, workload, kernel errors and device health separately.
16. **How do you identify a hot thread?** Use top -H -p PID with the actual process ID. Sort by CPU and observe several samples.
17. **What is a context switch?** The scheduler switches execution between tasks. Compare the cs rate in vmstat with the normal workload.
18. **How can a container be slow on an idle host?** A CPU quota can throttle it. On cgroup v2, compare cpu.max with changes in the throttling counters in cpu.stat.
19. **What suggests a recent load spike is easing?** A lower one-minute average than the longer averages is a clue. Confirm with current queue depth and response times.
20. **What should you report during an incident?** State the user impact, time window, CPU and queue observations, affected processes and the next check. Separate suspected causes from confirmed findings.

### Reference manuals

- [uptime and load averages](https://man7.org/linux/man-pages/man1/uptime.1.html)
- [vmstat fields](https://man7.org/linux/man-pages/man8/vmstat.8.html)
- [ps process states and CPU accounting](https://man7.org/linux/man-pages/man1/ps.1.html)
- [top interactive controls](https://man7.org/linux/man-pages/man1/top.1.html)
