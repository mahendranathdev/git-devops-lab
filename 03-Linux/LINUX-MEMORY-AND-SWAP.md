# Linux memory management and swap

**Practice question** • A monitoring alert says RAM is 95% full. The DNS server is still answering queries. Do you restart the service?

Start by asking what the alert measures. A monitor that counts file cache as occupied RAM can show 95% even when applications have room to grow. Check available memory, evidence of stalls and actual query latency before changing anything.

**20-minute plan** • Spend 5 minutes on the concepts, 10 running the read-only checks and 5 explaining the scenarios aloud. The examples assume a Linux host such as Rocky Linux or Linux Mint. Run them on a machine you administer.

## 1. From a PID to physical memory

A process has a virtual address space. Linux maps parts of it to physical RAM in chunks called pages. A process can reserve more address space than it currently uses. A page fault occurs when an access needs the kernel to establish or fix a mapping. Many page faults are routine.

```mermaid
flowchart TD
    A["Process accesses a virtual address"] --> B{"Page mapped and accessible?"}
    B -->|Yes| C["Access RAM"]
    B -->|No| D["Kernel handles page fault"]
    D --> E{"Valid access?"}
    E -->|Yes| F["Map a page, allocate memory or load data"]
    F --> C
    E -->|No| G["Signal the process"]
```

| Term | Meaning | Why an admin cares |
|---|---|---|
| RAM | Physical working memory | Applications and the kernel share it. |
| Page cache | File data kept in RAM | Linux can reclaim clean cached pages and reread the file later. Dirty pages may need writing first. |
| Anonymous memory | Pages such as process heap and stack without a normal backing file | Linux may move eligible pages to swap under pressure. |
| Swap | Backing storage for eligible pages, often a disk partition, file or compressed RAM device | Accessing disk-backed swap can add latency. |
| VSZ | Virtual address space size | A large value alone tells you little about RAM pressure. |
| RSS | Resident pages mapped by a process | Summing RSS across processes can count shared pages multiple times. |
| PSS | Resident memory with shared pages divided among the processes mapping them | Useful when comparing workers that share libraries. |
| OOM | Out of memory | If the kernel cannot satisfy an allocation after reclaim, it may kill a process within the affected scope. |

## 2. Lab • Is the host short of RAM?

### Step 1. Check capacity and headroom

```bash
free -h
grep -E '^(MemTotal|MemFree|MemAvailable|Cached|SwapTotal|SwapFree):' /proc/meminfo
swapon --show
```

Read the **Mem** row first. The **free** column counts unused RAM. **Available** estimates how much memory applications can obtain without swapping. It already accounts for some reclaimable cache, so do not add the cache column to it. The **Swap** row shows capacity and occupancy. An empty device list and zero swap total usually mean no active swap.

**Practice calculation** • With 16 GiB total, 0.8 GiB free and 6 GiB available, a monitor using only free RAM reports 95% occupied. The available estimate is still 37.5% of total. Check the trend and application response time before escalating.

### Step 2. Check current activity

```bash
vmstat 1 6
if [ -r /proc/pressure/memory ]; then
    cat /proc/pressure/memory
else
    echo "Memory pressure metrics unavailable on this system"
fi
```

Read the last five rows for current rates. The first row averages rates since boot. The memory columns are snapshots.

| Field | What to look for |
|---|---|
| `si` | Pages being read back from swap, shown as a data rate |
| `so` | Data moving out to swap per second |
| `wa` | CPU time waiting for I/O, which may have other causes |
| `b` | Processes blocked on I/O |
| PSI `some` | Time when at least one task was stalled by memory pressure |
| PSI `full` | Time when all non-idle tasks in scope were stalled together |

PSI means pressure stall information. The averages cover 10, 60 and 300 seconds. A `some avg10=4.00` reading means roughly 4% of recent time involved a memory stall. Compare with normal operation. A host with no swap can still experience severe pressure.

### Step 3. Identify processes and inspect one PID

```bash
ps -eo pid,user,comm,rss,vsz,%mem --sort=-rss | head -n 11
pid=$$
ps -p "$pid" -o pid,comm,rss,vsz,%mem
grep -E '^(Name|VmSize|VmRSS|VmSwap):' "/proc/$pid/status"
if [ -r "/proc/$pid/smaps_rollup" ]; then
    grep -E '^(Rss|Pss|Swap):' "/proc/$pid/smaps_rollup"
fi
```

The first command shows up to ten processes plus the header. RSS and VSZ here are in KiB. Divide by 1024 to get MiB. The exercise uses your current shell through `$$`. Repeat with a PID from the list if you have permission. Compare samples at similar traffic levels. A single large process does not prove a leak.

### Step 4. Connect the PID to systemd and check for kills

On a systemd host, replace `sshd.service` with the unit you are investigating. Some distributions use `ssh.service`. These checks do not restart it.

```bash
unit=sshd.service
systemctl status "$unit" --no-pager -l
systemctl show "$unit" -p MainPID -p MemoryCurrent -p MemoryMax -p ControlGroup
sudo journalctl -u "$unit" -b -n 30 --no-pager
sudo journalctl -k -b --no-pager | grep -Ei 'out of memory|oom-kill|killed process'
```

A service can include multiple workers. Its cgroup memory usage can differ from the main PID's RSS. For an incident before reboot, inspect the previous boot with `journalctl -k -b -1` if logs were retained. No matching lines means this search found no evidence in the available logs.

### Step 5. Check a service limit on cgroup v2

```bash
unit=sshd.service
group=$(systemctl show "$unit" -p ControlGroup --value)
if [ -n "$group" ] && [ -r "/sys/fs/cgroup$group/memory.events" ]; then
    for metric in memory.current memory.max memory.events; do
        printf '\n%s\n' "$metric"
        cat "/sys/fs/cgroup$group/$metric"
    done
else
    echo "Check the unit name, cgroup version and permissions"
fi
```

The first two files show current bytes and the configured hard limit. A value of `max` means there is no hard cap at this level. A parent group may still impose one. Compare `oom_kill` across time and correlate changes with logs. An old count alone cannot date a failure.

For Docker, use `docker stats --no-stream` and inspect the affected container with `docker inspect --format '{{.State.OOMKilled}}' CONTAINER_NAME`. Replace the placeholder first. Exit code 137 alone cannot establish the cause.

## 3. Make the incident decision

```mermaid
flowchart TD
    A["Memory alert"] --> B{"Service killed or restarted?"}
    B -->|Yes| C["Check kernel logs and cgroup events"]
    B -->|No| D{"Low headroom and sustained stalls?"}
    D -->|Yes| E["Compare process growth and workload"]
    D -->|No| F["Review alert formula and latency"]
    C --> G["Check host and service limits"]
```

| Example observations | Interpretation and next action |
|---|---|
| 6 GiB available, 2 GiB swap occupied, no swap traffic, stable latency | Cold pages may remain in swap. Review the trend and leave the service running. |
| Available RAM keeps falling, sustained swap reads and writes, rising stalls and slow DNS replies | Memory pressure is plausible. Identify growing processes and correlate with query load. Consider moving load to a healthy replica if the incident plan permits. |
| Host has 8 GiB available, service has a 512 MiB limit, OOM kills increased | Look for a service-level limit or parent limit. Compare normal usage and recent deployments before changing limits. |

Avoid clearing caches, running `swapoff -a` or restarting a production service just to improve a dashboard number. Those actions can increase I/O, exhaust RAM or interrupt users. Preserve timestamps and logs first.

## 4. Interview practice

1. **Why does Linux use spare RAM?** It caches data to avoid repeated storage reads.
2. **Which field in free should you check first?** Available, because it estimates usable headroom after reclaim.
3. **What is a page?** A unit the kernel uses to manage memory mappings. Check the base size with `getconf PAGESIZE`.
4. **What is virtual memory?** The address space a process uses, mapped by the operating system to memory or other backing resources.
5. **What is a minor page fault?** The kernel resolves the fault without loading the page from storage.
6. **What is a major page fault?** Resolving it requires I/O, which may involve a file or swap.
7. **Can VSZ exceed physical RAM?** Yes. Virtual mappings need not all be resident.
8. **How do you find the largest resident processes?** Sort `ps` by descending RSS or press Shift+M in `top`.
9. **Why use PSS?** It apportions shared pages when comparing processes.
10. **What is swap?** Backing space for eligible memory pages that the kernel moves out of ordinary RAM.
11. **How do you list active swap?** Run `swapon --show` or read `/proc/swaps`.
12. **Is occupied swap an incident?** Check recent swap activity, stalls and application latency before deciding.
13. **How do you check swappiness?** Run `sysctl vm.swappiness`. It influences the relative cost of swapping versus reclaiming file pages. It is not a RAM percentage threshold.
14. **What is thrashing?** Repeated eviction and reloading consume so much time that useful work slows sharply.
15. **What does the OOM killer do?** It selects a victim to free memory under severe allocation pressure.
16. **Does the largest process always die?** No. Eligibility, the affected memory scope and OOM scoring influence selection.
17. **Why can a container die while the host has free RAM?** Its cgroup or a parent can reach a memory limit.
18. **How would you investigate a leak?** Compare memory over repeated workload cycles, check whether it settles after traffic falls and use application profiling to confirm.
19. **How do you connect a service to its PID?** Run `systemctl show UNIT -p MainPID` and inspect the service cgroup for workers.
20. **What would you say during a high-memory incident?** “I checked available RAM and current swap activity, compared memory stalls with response times, and reviewed the service limit and kernel logs. I’ll use that evidence to decide whether we need to move load or fix an application issue.”

## References

- [free manual](https://man7.org/linux/man-pages/man1/free.1.html)
- [vmstat manual](https://man7.org/linux/man-pages/man8/vmstat.8.html)
- [Linux kernel pressure stall information](https://docs.kernel.org/accounting/psi.html)
- [Linux kernel cgroup v2 memory controller](https://docs.kernel.org/admin-guide/cgroup-v2.html)
