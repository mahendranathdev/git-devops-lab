# Linux Process Management for DevOps Engineers

[Home](../README.md) · [Linux boot process](LINUX-BOOT-PROCESS.md) · [Practical lab](#16-hands-on-practical-lab) · [Interview questions](#17-devops-interview-questions)

## 1. What is a process?

A **program** is a set of instructions stored on disk. A **process** is an instance of a program in execution. Run `sleep 300` in two terminals and Linux creates two separate processes with different IDs.

| Program | Process |
|---|---|
| Stored on disk | Has a virtual address space |
| Passive instructions | An execution instance that can run, sleep or stop |
| No PID | Has a PID |
| Example `/usr/bin/sleep` | Example `sleep 300` |

## 2. Linux Process Architecture

```mermaid
flowchart TD
 A[User] --> B[Shell or terminal]
 B --> C[System calls]
 C --> D[Linux kernel]
 D --> E[Process scheduler]
 D --> F[Memory management]
 D --> G[Device drivers]
 E --> H[CPU]
 F --> I[RAM]
 G --> J[Hardware devices]
```

The Linux kernel manages process creation, CPU allocation, memory, scheduling and termination.

## 3. Process Hierarchy

Linux processes follow a parent-child hierarchy. A typical server might look like this.

```mermaid
flowchart TD
 A[systemd · PID 1] --> B[sshd]
 A --> C[httpd]
 A --> D[crond]
 B --> E[SSH session]
 E --> F[bash]
 F --> G[top]
 F --> H[sleep]
 C --> I[Worker process 1]
 C --> J[Worker process 2]
```

| Identifier | Full form | Purpose |
|---|---|---|
| PID | Process ID | Identifies a process |
| PPID | Parent process ID | Identifies its parent |
| UID | User ID | Identifies a user |
| GID | Group ID | Identifies a group |
| TID | Thread ID | Identifies a thread |
| PGID | Process group ID | Groups related processes |
| SID | Session ID | Identifies a session |

```bash
echo $$
echo $PPID
ps -ef
pstree -p
ps -p 1
```

In an interactive Bash shell, `$$` gives the shell PID and `$PPID` gives its parent's PID. Compare them with the tree from `pstree -p`. On Rocky Linux the first userspace process, PID 1, is usually systemd.

## 4. Process Creation

```mermaid
flowchart TD
 A[Parent process · Bash] --> B["fork()"]
 B --> C[Parent continues]
 B --> D[Child process]
 D --> E["exec()"]
 E --> F[Execute new program]
 F --> G["exit()"]
 G --> H[Parent collects exit status]
 C --> I["wait()"]
 I --> H
```

| Function | Purpose |
|---|---|
| `fork()` | Creates a child process with a new PID |
| `exec()` family | Replaces the current process image with another program |
| `wait()` | Collects a child's status |
| `exit()` | Terminates a process normally |
| `getpid()` | Returns the current PID |
| `getppid()` | Returns the parent PID |

**Interview point.** A successful exec preserves the PID because it replaces the existing process image.

## 5. Process Memory Structure

Each process normally has its own virtual address space. This simplified layout shows the main regions. Their actual addresses vary.

```mermaid
flowchart TD
 A[High virtual addresses] --> B[Stack]
 B --> C[Memory mappings and shared libraries]
 C --> D[Heap]
 D --> E[BSS segment]
 E --> F[Data segment]
 F --> G[Text segment]
 G --> H[Low virtual addresses]
```

| Segment | Purpose |
|---|---|
| Text | Executable instructions |
| Data | Initialized global and static variables |
| BSS | Zero-initialized global and static variables |
| Heap | Dynamic memory allocation |
| Stack | Function calls and local variables |
| Memory mappings | Shared libraries and mapped files |

```bash
cat /proc/$$/status
cat /proc/$$/maps
pmap $$
```

## 6. Process Control Block (PCB)

The kernel keeps track of each task using a structure called `task_struct`. It contains information and references that help Linux manage processes and switch between them.

```mermaid
flowchart TD
 A[task_struct] --> B[PID and parent]
 A --> C[Process state]
 A --> D[Scheduling information]
 A --> E[Memory information]
 A --> F[Open files]
 A --> G[Credentials and signals]
```

## 7. Process States

```mermaid
flowchart TD
 A[Created] --> B[Ready to run]
 B --> C[Running]
 C -->|Preempted| B
 C -->|Wait for event| D[Sleeping]
 D -->|Event completed| B
 C -->|SIGSTOP| E[Stopped]
 E -->|SIGCONT| B
 C -->|Exit| F[Zombie]
 F -->|Parent collects status| G[Removed]
```

| Code | State | Meaning |
|---|---|---|
| R | Running or runnable | Executing or waiting for CPU |
| S | Interruptible sleep | Waiting for an event |
| D | Uninterruptible sleep | Often waiting for kernel I/O |
| T | Stopped | Execution suspended |
| t | Tracing stop | Stopped by a debugger |
| Z | Zombie | Exited with status still uncollected |
| I | Idle | Idle kernel thread |
| X | Dead | Terminated, rarely visible |

```bash
ps -eo pid,ppid,user,stat,comm
```

Count processes by state with `awk`. The single-letter `state` column avoids counting flags like `S+` separately from `S`.

```bash
ps -eo state= | awk '{count[$1]++}
END {for (s in count) print s, count[s]}'
```

## 8. Process vs Thread

A thread is an execution unit within a process.

```mermaid
flowchart TD
 A[Process] --> B[Shared memory]
 A --> C[Shared open files]
 A --> D[Thread 1]
 A --> E[Thread 2]
 A --> F[Thread 3]
 D --> G[Private stack 1]
 E --> H[Private stack 2]
 F --> I[Private stack 3]
```

| Process | Thread |
|---|---|
| Usually separate address space | Shares the process address space |
| Own process ID | Own thread ID |
| Generally higher creation overhead | Generally lower creation overhead |
| Uses interprocess communication | Can communicate through shared memory |
| Stronger isolation | A crash can affect the entire process |

```bash
ps -eLf
top -H
ps -T -p $$
```

Press `q` to leave top.

## 9. Zombie and Orphan Processes

### Zombie process

A child has finished execution, but its parent has not collected its exit status.

```mermaid
flowchart TD
 A[Parent process] --> B[Child process]
 B --> C[Child exits]
 C --> D[Parent has not collected status]
 D --> E[Zombie · Z]
 E --> F[Parent collects status]
 F --> G[Entry removed]
```

```bash
ps -eo pid,ppid,stat,comm | awk '$3 ~ /^Z/'
```

**A zombie has already exited.** Sending `kill -9` cannot remove it. Investigate the parent identified by PPID and whether it collects child statuses.

### Orphan process

A process becomes an orphan when its parent exits while the child remains alive.

```mermaid
flowchart TD
 A[Parent exits] --> B[Child continues running]
 B --> C[Orphan process]
 C --> D[Adopted by a subreaper or PID 1]
```

| Zombie | Orphan |
|---|---|
| Already exited | Still alive |
| Waiting for exit status collection | Original parent has exited |
| Cannot execute instructions | Can continue executing |
| State Z | Can have normal process states |

## 10. Foreground and Background Processes

Run `sleep 300` in the foreground and the shell waits for it to finish. Press Ctrl+C to interrupt it. Run `sleep 300 &` in the background and the prompt returns immediately.

| Command | Purpose |
|---|---|
| `jobs -l` | List shell jobs with PIDs |
| `fg %1` | Bring job 1 to the foreground |
| `bg %1` | Resume job 1 in the background |
| Ctrl+Z | Suspend the foreground job |
| Ctrl+C | Send SIGINT to the foreground process group |
| `echo $!` | Show the latest background job PID |
| `nohup` | Run a command ignoring hangup signals |
| `disown` | Remove a job from Bash job management |

Use the actual job number shown by `jobs -l`. A shell job number and a Linux PID are different identifiers.

## 11. Process Signals

Signals allow processes and the kernel to communicate events.

| Signal | Number on x86-64 Linux | Purpose |
|---|---:|---|
| SIGHUP | 1 | Hangup, sometimes configuration reload |
| SIGINT | 2 | Interrupt |
| SIGQUIT | 3 | Quit and normally request a core dump |
| SIGKILL | 9 | Force termination |
| SIGTERM | 15 | Request graceful termination |
| SIGCONT | 18 | Continue execution |
| SIGSTOP | 19 | Suspend execution |
| SIGTSTP | 20 | Terminal stop request |

List signals with `kill -l`.

### SIGTERM vs SIGKILL

| SIGTERM | SIGKILL |
|---|---|
| Allows application cleanup | No application cleanup |
| Can be handled or ignored | Cannot be caught or ignored |
| Preferred first attempt | Last resort |
| `kill -15 PID` | `kill -9 PID` |

A task in uninterruptible sleep may remain visible after SIGKILL until the kernel operation returns. Verify process identity and service impact before sending signals.

## 12. CPU Scheduling and Context Switching

The scheduler decides which runnable task receives CPU time. A context switch occurs when a CPU changes from executing one task to another.

```mermaid
flowchart TD
 A[Runnable tasks] --> B[Linux scheduler]
 B --> C[CPU executes task A]
 C --> D[Save execution context]
 D --> E[Restore task B context]
 E --> F[CPU executes task B]
```

```bash
vmstat 1 5
```

Use the later rows for one-second samples. The first row includes averages since boot for many counters.

| Column | Meaning |
|---|---|
| r | Runnable tasks |
| b | Tasks blocked waiting for I/O |
| in | Interrupts per second |
| cs | Context switches per second |
| us | User CPU time |
| sy | System CPU time |
| id | Idle CPU time |
| wa | I/O wait time |

## 13. Nice and Renice

Nice values influence CPU scheduling priority for normal tasks competing for CPU time.

| Nice value | Relative scheduling priority |
|---|---|
| -20 | Highest |
| -10 | Higher |
| 0 | Normal default |
| 10 | Lower |
| 19 | Lowest |

Use `nice` to start a process with an adjustment to the inherited nice value. Use `renice` to change an existing process. In a lab shell starting at nice 0, try these commands together.

```bash
nice -n 10 sleep 300 &
renice -n 15 -p "$!"
ps -eo pid,ni,pri,comm
```

The temporary process exits after five minutes. Lowering the nice value generally requires extra privileges.

## 14. Important Process Management Commands

| Command | Purpose |
|---|---|
| `ps -ef` | List processes with parents |
| `ps aux` | Display process resource usage |
| `top` | Live process monitoring |
| `htop` | Interactive monitoring if installed |
| `pstree -p` | Process hierarchy |
| `pgrep -a sshd` | Find matching processes |
| `pidof sshd` | Find process IDs |
| `lsof -p PID` | Open files of a process |
| `pmap PID` | Memory mappings |
| `strace -p PID` | Trace system calls |
| `uptime` | Load averages |
| `nproc` | Available CPU count |
| `free -h` | Memory utilization |

Replace PID with a verified process ID. Tracing can affect production performance and expose sensitive data. Practise on a lab VM.

## 15. Production Troubleshooting

### Top 10 CPU-consuming processes

```bash
ps -eo pid,ppid,user,comm,%cpu --sort=-%cpu | head -n 11
```

The first line is the header. The CPU percentage in ps is averaged over process lifetime. Check `top` for recent activity.

### Top 10 memory-consuming processes

```bash
ps -eo pid,user,comm,%mem,rss --sort=-%mem | head -n 11
```

RSS is resident memory in KiB on Linux ps. Shared pages can appear in multiple processes.

### Find processes in D state

```bash
ps -eo pid,ppid,stat,comm,wchan | awk '$3 ~ /^D/'
```

Linux load averages include runnable and uninterruptible tasks. A server can therefore show high load and low CPU use when many tasks wait on storage. Check `vmstat 1 5` and, if installed, `iostat -xz 1 5`.

### Check elapsed time and process details

```bash
ps -eo pid,etime,comm
cat /proc/$$/status
ls -l /proc/$$/fd
cat /proc/$$/limits
```

### Troubleshooting workflow

```mermaid
flowchart TD
 A[Server is slow] --> B[Check uptime and top]
 B --> C{Resource bottleneck?}
 C -->|CPU| D[Inspect busy processes]
 C -->|Memory| E[Check free and RSS]
 C -->|Disk| F[Check vmstat and iostat]
 C -->|Blocked tasks| G[Inspect D state and storage]
 D --> H[Identify root cause]
 E --> H
 F --> H
 G --> H
 H --> I[Plan corrective action]
 I --> J[Verify performance]
```

## 16. Hands-on Practical Lab

Use one interactive Bash terminal on a Rocky Linux practice VM. Complete the steps within ten minutes. If the sleep job finishes early, start again from step 1 so you have a fresh PID. Check `jobs -l` before sending signals.

### Step 1. Create a process

```bash
sleep 600 &
lab_pid=$!
echo "$lab_pid"
```

### Step 2. Check its details

```bash
ps -o pid,ppid,stat,ni,comm -p "$lab_pid"
```

Expect `sleep`, a PPID matching `echo $$` and usually state S.

### Step 3. Suspend the process

```bash
kill -STOP "$lab_pid"
ps -o pid,stat,comm -p "$lab_pid"
```

Expect state T. The PID stays the same.

### Step 4. Resume the process

```bash
kill -CONT "$lab_pid"
ps -o pid,stat,comm -p "$lab_pid"
```

The process usually returns to S while it waits for its timer.

### Step 5. Change priority

```bash
renice -n 10 -p "$lab_pid"
ps -o pid,ni,comm -p "$lab_pid"
```

Check the NI column for 10.

### Step 6. Terminate the process

```bash
kill -TERM "$lab_pid"
wait "$lab_pid"
```

Bash may print Terminated. A wait status of 143 is expected for SIGTERM in this example.

### Step 7. Verify termination

```bash
ps -p "$lab_pid"
unset lab_pid
```

The sleep process should no longer appear.

## 17. DevOps Interview Questions

Practise answering these aloud.

1. What is the difference between a program and a process?
2. What are PID and PPID?
3. Why does systemd have PID 1?
4. What is the difference between a process and a thread?
5. How does `fork()` work?
6. What is the difference between `fork()` and `exec()`?
7. What is a zombie process?
8. What is an orphan process?
9. Why can a process remain after `kill -9`?
10. What is D state?
11. What is context switching?
12. What is the difference between `nice` and `renice`?
13. How do you troubleshoot high CPU utilization?
14. How do you identify a memory-consuming process?
15. Can a server have a high load average with low CPU utilization?

## 18. Our Linux Learning Roadmap

| Order | Topic | Status |
|---|---|---|
| 1 | [Linux Boot Process](LINUX-BOOT-PROCESS.md) | Completed |
| 2 | Process Management | Current |
| 3 | Memory Management | Next |
| 4 | Filesystems and Inodes | Upcoming |
| 5 | Disk Management and LVM | Upcoming |
| 6 | systemd and Service Management | Upcoming |
| 7 | Linux Networking | Upcoming |
| 8 | Linux Performance Troubleshooting | Upcoming |
| 9 | Namespaces and Cgroups | Upcoming |
| 10 | Docker and Kubernetes Internals | Upcoming |

**Study routine.** Spend about 30% of your time reading and 70% practising. For each command, explain what it does, why you use it and when you would use it in production. Complete the lab, then answer the 15 questions one at a time without looking at the notes.
