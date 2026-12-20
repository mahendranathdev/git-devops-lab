# Linux Memory Management for DevOps Engineers

[Home](../README.md) · [Previous chapter · Process management](LINUX-PROCESS-MANAGEMENT.md) · [Practice lab](#8-read-only-lab) · [Interview practice](#9-interview-questions-and-answers)

## 1. From PID to memory

A PID identifies a process. To understand its memory use, ask how much address space it has, how much is in RAM and how much it shares with other processes.

| Metric | Meaning |
|---|---|
| VSZ or VIRT | Total virtual address space, including mappings that may never occupy RAM |
| RSS or RES | Resident pages counted for that process, including shared pages |
| PSS | Resident memory with shared pages divided among the processes mapping them |
| USS | Memory unique to the process, commonly estimated from private clean and dirty pages |

**Example.** Two workers each have 100 MiB of private RAM and share the same 60 MiB library pages. Each has an RSS of 160 MiB and a PSS of 130 MiB. Adding RSS gives 320 MiB. The pages actually occupy 260 MiB.

```mermaid
flowchart TD
 A[Worker A] --> B[Private 100 MiB]
 A --> C[Shared library 60 MiB]
 D[Worker B] --> C
 D --> E[Private 100 MiB]
```

## 2. Virtual memory and paging

A process uses virtual addresses. The CPU's memory management unit translates them to physical addresses using mappings maintained by the kernel. A page is a block of virtual memory. A frame is a block of physical RAM that can hold a page.

```mermaid
flowchart TD
 A[Virtual address] --> B{Translation cached in TLB?}
 B -->|Yes| C[Access RAM if permitted]
 B -->|No| D[Consult page tables]
 D -->|Present and permitted| C
 D -->|Missing or access denied| E[Page fault]
```

The TLB caches recent address translations. A TLB miss alone does not imply a page fault. Check the base page size with `getconf PAGESIZE`. A common result is 4096 bytes, or 4 KiB. Huge pages can be larger.

## 3. Page faults and copy-on-write

A page fault lets the kernel handle an access the CPU could not complete directly.

- **Minor fault.** No storage read is needed. Examples include allocating a fresh zero-filled page or mapping a file page already cached in RAM.
- **Major fault.** I/O is needed, for example to read an uncached file page or retrieve a swapped-out page.
- **Invalid access.** If the kernel cannot resolve the access, it may send SIGSEGV.

After `fork()`, parent and child can initially share private pages. When one writes, the kernel can give the writer a private copy. This is copy-on-write.

```mermaid
flowchart TD
 A[Parent and child share a page] --> B[Child writes]
 B --> C[Kernel handles write fault]
 C --> D[Parent retains original]
 C --> E[Child writes private copy]
```

## 4. RAM, page cache and available memory

Linux uses spare RAM to cache file data. Reading the same file again can be faster because the required pages may already be in memory.

```bash
free -h
grep -E '^(MemTotal|MemFree|MemAvailable|Buffers|Cached|Dirty|Writeback|Slab|SReclaimable|SwapTotal|SwapFree):' /proc/meminfo
```

| Field | How to interpret it |
|---|---|
| total | RAM usable by the kernel |
| free | RAM currently unused |
| available | Estimated RAM available for new workloads without swapping |
| buff/cache | Buffers, page cache and reclaimable kernel caches, depending on the tool version |
| Dirty | Modified pages waiting to be written back |
| Writeback | Pages being written back now |
| Slab | Kernel object caches, only some of which are reclaimable |

Clean file pages can be discarded and read again. Dirty file pages generally require writeback before reuse. Avoid adding overlapping fields from /proc/meminfo.

**Example.** A 16 GiB server with 400 MiB free and 7 GiB available may be healthy. Check trends, stalls and application latency before diagnosing a shortage.

## 5. Swap, reclaim and thrashing

Swap provides backing storage for eligible pages such as anonymous application memory. It can be a partition, file or compressed device. Linux can use swap while some RAM remains free.

```mermaid
flowchart TD
 A[Memory pressure] --> B[Kernel looks for reclaimable pages]
 B --> C[Discard clean file pages]
 B --> D[Write back dirty file pages]
 B --> E[Move eligible pages to swap if available]
 C --> F[Reuse RAM]
 D --> F
 E --> F
```

```bash
swapon --show
cat /proc/sys/vm/swappiness
vmstat 1 5
```

Read the later rows of vmstat for one-second intervals. The first row includes averages since boot.

| Column | Meaning |
|---|---|
| swpd | Amount of swap in use |
| si | Data brought in from swap per second |
| so | Data sent out to swap per second |
| b | Tasks blocked waiting for I/O |
| wa | CPU time accounted as I/O wait |

Swappiness influences the relative cost the kernel assigns to swapping versus reclaiming file pages. It is not a RAM usage threshold. **Thrashing** occurs when the system repeatedly moves needed pages in and out and makes little useful progress. Look for sustained paging, stalls and slow responses together.

## 6. OOM killer and container limits

If reclaim cannot satisfy an allocation, Linux may invoke the out-of-memory killer. It selects an eligible task using a score influenced by memory use and `oom_score_adj`. The largest RSS alone does not determine the victim.

```mermaid
flowchart TD
 A[Allocation cannot be satisfied] --> B{Where is the constraint?}
 B -->|Host| C[Inspect host pressure and kernel logs]
 B -->|Memory cgroup| D[Inspect workload limit and events]
 C --> E[Identify affected process and timing]
 D --> E
```

```bash
journalctl -k -b --no-pager | grep -Ei 'out of memory|oom-kill|killed process|memory cgroup'
cat /proc/$$/oom_score
cat /proc/$$/oom_score_adj
cat /proc/$$/cgroup
```

Kernel logs may require additional permissions. For a cgroup v2 workload, inspect these files in its actual cgroup directory. A parent cgroup can impose a tighter limit.

| File | Meaning |
|---|---|
| memory.current | Current memory charged to the cgroup and descendants |
| memory.max | Hard limit in bytes, or max for no local hard limit |
| memory.events | Counters including high, max, oom and oom_kill |

A container can hit its limit while the host has available RAM. In Kubernetes, check the previous termination reason and events with `kubectl describe pod POD_NAME -n NAMESPACE`. Exit code 137 commonly indicates SIGKILL. It does not prove an OOM kill by itself.

## 7. Troubleshooting a slow Linux server

```bash
free -h
vmstat 1 5
cat /proc/pressure/memory
ps -eo pid,ppid,user,comm,rss,vsz,%mem --sort=-rss | head -n 11
```

On systems with pressure stall information (PSI), `some` means at least one task stalled on memory. `full` means all non-idle tasks in scope stalled together. The averages cover 10, 60 and 300 seconds. Compare them with normal behavior and application latency.

| Observation | Next check |
|---|---|
| Low free, healthy available, low stalls | Check whether cache explains the difference |
| Swap occupied, si and so near zero | Look for earlier pressure and compare later samples |
| Available falling, sustained paging and stalls | Rank processes by RSS, then inspect PSS and workload changes |
| One service grows steadily | Compare private memory under similar load over time before calling it a leak |
| Container restarts while host looks healthy | Inspect its cgroup limits, events and termination reason |

Avoid clearing caches, disabling swap or killing processes as a first diagnostic step.

## 8. Read-only lab

Use one Bash terminal on a Rocky Linux practice VM. These commands inspect your shell and the host without changing memory settings.

**Step 1. Identify your shell and page size.**

```bash
lab_pid=$$
echo "$lab_pid"
getconf PAGESIZE
```

**Step 2. Compare virtual and resident memory.**

```bash
ps -p "$lab_pid" -o pid,comm,vsz,rss,%mem,min_flt,maj_flt
grep -E '^(VmSize|VmRSS|VmSwap|Threads):' /proc/"$lab_pid"/status
```

VSZ and RSS are in KiB on Linux ps. Fault counters are cumulative. A large virtual size alone does not establish a leak.

**Step 3. Inspect shared memory accounting.**

```bash
grep -E '^(Rss|Pss|Private_Clean|Private_Dirty|Swap):' /proc/"$lab_pid"/smaps_rollup
```

If the kernel exposes this file, compare PSS with RSS. PSS is usually lower when pages are shared. Small differences between separate snapshots are normal.

**Step 4. Check the host.**

```bash
free -h
swapon --show
vmstat 1 5
```

Record available RAM, swap usage and the last four si and so samples. No output from swapon usually means no active swap.

**Step 5. Explain the result aloud.**

“My shell has PID __. Its virtual size is __ KiB and its RSS is __ KiB. The host has __ available. During my sample, swap activity was __. Based on these observations, I would check __ next.”

## 9. Interview questions and answers

Try answering each question aloud before reading the answer.

1. **What is virtual memory?** A per-process address space mapped by the kernel and hardware to memory resources. It works even without swap.
2. **What is the difference between a page and a frame?** A page is a virtual memory block. A frame is physical RAM that can hold one.
3. **What does the TLB do?** It caches address translations to reduce page-table lookups.
4. **How do minor and major faults differ?** A minor fault needs no storage read. A major fault requires I/O.
5. **What happens to memory after fork?** Private pages can initially be shared through copy-on-write. A write can trigger a private copy.
6. **Why can free RAM be low on a healthy server?** Linux uses spare RAM for caches that can be reclaimed.
7. **Which free output field would you check first?** Available, because it estimates how much memory new workloads can use without swapping.
8. **How do VSZ, RSS and PSS differ?** VSZ measures virtual space, RSS counts resident pages and PSS divides shared resident pages proportionally.
9. **What is page cache?** File data kept in RAM to reduce repeated storage reads.
10. **Does used swap always mean current pressure?** No. Cold pages can remain in swap after pressure subsides. Check si and so over time.
11. **Does swappiness 60 mean swapping begins at 60% RAM usage?** No. It influences reclaim choices, not a percentage threshold.
12. **How would you identify thrashing?** Look for sustained paging and memory stalls alongside poor application progress.
13. **How would you investigate a suspected memory leak?** Track private memory and PSS at comparable load over time, then use application-specific profiling.
14. **What does the OOM killer do?** It terminates an eligible task to release memory when the kernel cannot satisfy an allocation through reclaim.
15. **Why might a pod be OOMKilled when its node has free RAM?** The workload may have reached a cgroup limit. Check its limits, termination reason and memory events.

**Next topic:** Filesystems and inodes.
