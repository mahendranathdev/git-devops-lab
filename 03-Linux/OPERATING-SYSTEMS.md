# Operating systems for Linux and DevOps

[Neso Academy playlist](https://www.youtube.com/playlist?list=PLBlnK6fEyqRiVhbXDGLXDk_OQAeuVcp2O) · [Repository home](../README.md) · 77 entries · 10 Linux labs

**How to study**  Start with the diagram, read one explanation and predict the example before opening it. Use the video links to replay a step. Run the labs in a Linux Bash terminal with procps and Python 3. No root access is needed.

**Coverage**  These original notes use the available YouTube transcripts and chapter markers for 66 lessons. Lessons 26, 27, 57, 59 and 62 use the instructor’s outline because captions were missing or unreliable. The last six videos are short chapter previews. Their explanations are supplemental study material. Examples and diagrams are original unless marked as lecture calculations. Caption timestamps are approximate.

## Contents

- [1–6  Foundations](#foundations)
- [7–15  Interfaces and boot](#interfaces-and-boot)
- [16–22  Processes](#processes)
- [23–30  Communication](#communication)
- [31–35  Threads](#threads)
- [36–39  Scheduling decisions](#scheduling-decisions)
- [40–55  Scheduling practice](#scheduling-practice)
- [56–66  Synchronization](#synchronization)
- [67–71  Exam practice](#exam-practice)
- [72–77  Chapter previews](#chapter-previews)

## Foundations


```mermaid
flowchart TD
    n0["Application"] --> n1["System call"] --> n2["Kernel"]
    n2 --> n3["CPU scheduler"] --> n4["Core"]
    n2 --> n5["Driver"] --> n6["Controller"]
    n6 --> n7["Completion interrupt"] --> n2
```


### 01 · What is an OS?

[Introduction to Operating Systems](https://www.youtube.com/watch?v=vBURTt97EkA) · 16:45 · Transcript · [1:22 Computer system structure](https://www.youtube.com/watch?v=vBURTt97EkA&t=82s) · [4:05 The role of an OS](https://www.youtube.com/watch?v=vBURTt97EkA&t=245s) · [8:20 OS functions and definition](https://www.youtube.com/watch?v=vBURTt97EkA&t=500s) · [11:30 Types, functions, and goals](https://www.youtube.com/watch?v=vBURTt97EkA&t=690s)

An operating system lets unrelated programs use one machine safely. It gives each program abstractions such as files, processes and virtual addresses. The kernel enforces the rules and allocates resources. A desktop user cares about response time while a batch server may favor throughput.

<details>
<summary>Example and reasoning</summary>

When you save a document, the editor chooses the bytes and filename. The kernel checks permissions, maps the file to storage and schedules writes. A successful buffered write alone does not prove the bytes survived a power loss.

</details>

### 02 · Who tells the CPU that work finished?

[Basics of OS (Computer System Operation)](https://www.youtube.com/watch?v=VjPgYcQqqN0) · 18:09 · Transcript · [1:41 Computer system components](https://www.youtube.com/watch?v=VjPgYcQqqN0&t=101s) · [9:42 The bootstrap program](https://www.youtube.com/watch?v=VjPgYcQqqN0&t=582s) · [11:59 Interrupt handling](https://www.youtube.com/watch?v=VjPgYcQqqN0&t=719s)

At startup, firmware initializes hardware and hands control to bootstrap code. During normal operation the CPU and device controllers can work concurrently. An interrupt lets a controller request attention. The processor saves enough state to enter the appropriate handler and later resume.

<details>
<summary>Example and reasoning</summary>

A disk read can leave the caller asleep. Completion processing marks the request done and wakes the caller. Other runnable tasks may still get the CPU first. Polling instead repeatedly checks readiness and consumes CPU time.

</details>

### 03 · Why have several kinds of storage?

[Basics of OS (Storage Structure)](https://www.youtube.com/watch?v=YcRd3WMbXnE) · 10:03 · Transcript · [0:26 Storage device hierarchy](https://www.youtube.com/watch?v=YcRd3WMbXnE&t=26s) · [3:01 Main memory function](https://www.youtube.com/watch?v=YcRd3WMbXnE&t=181s) · [4:50 Impact of RAM on speed](https://www.youtube.com/watch?v=YcRd3WMbXnE&t=290s) · [7:19 Volatile vs non-volatile](https://www.youtube.com/watch?v=YcRd3WMbXnE&t=439s)

Registers and caches keep frequently needed data close to execution units. RAM holds active code and data. SSDs and disks retain much larger collections without power. A hierarchy pays off because programs tend to revisit recent data and nearby addresses.

<details>
<summary>Example and reasoning</summary>

Adding RAM can prevent an active dataset from constantly being evicted. A calculation already fitting in cache may barely speed up. On Linux compare available memory with paging activity before blaming low free memory.

</details>

### 04 · Controller, driver and DMA

[Basics of OS (I/O Structure)](https://www.youtube.com/watch?v=F18RiREDkwE) · 12:45 · Transcript · [0:28 I/O Management Importance](https://www.youtube.com/watch?v=F18RiREDkwE&t=28s) · [1:54 Device Controllers and Drivers](https://www.youtube.com/watch?v=F18RiREDkwE&t=114s) · [4:51 Basic I/O Operation Workflow](https://www.youtube.com/watch?v=F18RiREDkwE&t=291s) · [9:02 Direct Memory Access (DMA)](https://www.youtube.com/watch?v=F18RiREDkwE&t=542s)

A controller is hardware that operates a device. Its driver translates OS requests into device-specific operations. With direct memory access, the driver sets up a transfer and the device moves a block to or from memory without CPU instructions copying every byte.

<details>
<summary>Example and reasoning</summary>

For a received packet, the driver supplies buffers, the device fills one, then the kernel processes the completion. DMA still needs setup and coordination. Interrupt coalescing can group several completions into one notification.

</details>

### 05 · One processor, many processors or a cluster?

[Computer System Architecture](https://www.youtube.com/watch?v=So9SR3qpWsM) · 13:54 · Transcript · [1:14 Single processor systems](https://www.youtube.com/watch?v=So9SR3qpWsM&t=74s) · [3:37 Multiprocessor advantages](https://www.youtube.com/watch?v=So9SR3qpWsM&t=217s) · [7:51 Types of multiprocessing](https://www.youtube.com/watch?v=So9SR3qpWsM&t=471s) · [10:08 Clustered systems](https://www.youtube.com/watch?v=So9SR3qpWsM&t=608s)

Symmetric multiprocessing allows peer processors to execute work under one OS. In an asymmetric design, particular processors have designated roles. A cluster connects separate machines, each with its own failure boundary. Coordination and shared resources limit scaling.

<details>
<summary>Example and reasoning</summary>

Two CPU cores can run two independent workers in parallel. They still share a host failure. Two hosts can tolerate one failure only if the remaining host can take over the workload and reach its data.

</details>

### 06 · Keeping the CPU useful

[Operating System Structure](https://www.youtube.com/watch?v=fvN98a_7AT4) · 12:17 · Transcript · [0:52 Multiprogramming explained](https://www.youtube.com/watch?v=fvN98a_7AT4&t=52s) · [6:01 Time sharing and processes](https://www.youtube.com/watch?v=fvN98a_7AT4&t=361s)

Multiprogramming keeps several jobs available so one can compute while another waits for I/O. Time sharing adds frequent switching to keep interacting users responsive. These techniques can create concurrency even on one core.

<details>
<summary>Example and reasoning</summary>

A backup waits 8 ms for disk. A shell can use part of that gap. If the backup becomes compute-heavy, timer-driven preemption can still give the shell a turn.

</details>

#### Lab 1

```bash
uname -sr
(lscpu 2>/dev/null || head -n 16 /proc/cpuinfo) | head -n 16
```

Compare the kernel release with CPU architecture. Check cores per socket and threads per core separately when available. Restricted containers may expose only partial CPU information.

[Back to contents](#contents)

## Interfaces and boot


```mermaid
flowchart TD
    n0["Firmware"] --> n1["Loader"] --> n2["Kernel"] --> n3["Early userspace"] --> n4["Root filesystem"] --> n5["Service manager"]
    n2 --> n6["Device drivers"] --> n4
```


### 07 · What does an OS provide?

[Operating System Services](https://www.youtube.com/watch?v=TQWERtMoKbI) · 13:17 · Transcript · [1:46 Program execution](https://www.youtube.com/watch?v=TQWERtMoKbI&t=106s) · [2:22 Input/output operations](https://www.youtube.com/watch?v=TQWERtMoKbI&t=142s) · [3:31 Filesystem manipulation](https://www.youtube.com/watch?v=TQWERtMoKbI&t=211s) · [4:35 Inter-process communications](https://www.youtube.com/watch?v=TQWERtMoKbI&t=275s) · [6:01 Error detection and handling](https://www.youtube.com/watch?v=TQWERtMoKbI&t=361s) · [7:32 Resource allocation](https://www.youtube.com/watch?v=TQWERtMoKbI&t=452s) · [8:58 Accounting](https://www.youtube.com/watch?v=TQWERtMoKbI&t=538s) · [9:50 Protection and security](https://www.youtube.com/watch?v=TQWERtMoKbI&t=590s)

Group services by who benefits. Applications need execution, file operations, communication and error handling. The system also allocates resources, accounts for usage and enforces protection. A service can touch several categories during one request.

<details>
<summary>Example and reasoning</summary>

If an upload fails, distinguish a denied path, exhausted space and an application quota. These look similar to a user but call for different evidence. Check the error code first.

</details>

### 08 · Shell or graphical interface?

[User Operating System Interface](https://www.youtube.com/watch?v=psDpbWscPuE) · 13:34 · Transcript · [0:30 CLI and GUI approaches](https://www.youtube.com/watch?v=psDpbWscPuE&t=30s) · [2:12 Understanding CLI and shells](https://www.youtube.com/watch?v=psDpbWscPuE&t=132s) · [4:08 Command execution methods](https://www.youtube.com/watch?v=psDpbWscPuE&t=248s) · [6:17 CLI demonstration in Linux](https://www.youtube.com/watch?v=psDpbWscPuE&t=377s) · [10:20 CLI demonstration in Windows](https://www.youtube.com/watch?v=psDpbWscPuE&t=620s) · [12:23 GUI example and conclusion](https://www.youtube.com/watch?v=psDpbWscPuE&t=743s)

A shell interprets commands, expands patterns and arranges pipelines. Some commands run inside the shell. Others launch executables. A graphical file manager can request the same kernel services through a different interface.

<details>
<summary>Example and reasoning</summary>

Run `type cd` and `type -a ls` in Bash. A separate child changing its own directory cannot change its parent’s directory. This explains why a shell needs a built-in cd.

</details>

### 09 · Crossing into the kernel

[System Calls](https://www.youtube.com/watch?v=lhToWeuWWfw) · 12:39 · Transcript · [0:36 User and kernel modes](https://www.youtube.com/watch?v=lhToWeuWWfw&t=36s) · [2:17 System call mechanism](https://www.youtube.com/watch?v=lhToWeuWWfw&t=137s) · [4:17 Example: File copying part 1](https://www.youtube.com/watch?v=lhToWeuWWfw&t=257s) · [9:30 File copying part 2 and closing](https://www.youtube.com/watch?v=lhToWeuWWfw&t=570s)

A library wrapper can prepare arguments and invoke a system call. The CPU enters a controlled kernel entry point, the kernel validates arguments and returns a result. A mode change can happen without switching to another task.

<details>
<summary>Example and reasoning</summary>

Copy a file conceptually by opening the source and destination, reading a buffer, writing all bytes actually read and repeating until EOF. Handle short writes and errors. Close both descriptors even on failure.

</details>

### 10 · Classifying system calls

[Types of System Calls](https://www.youtube.com/watch?v=EavqupVh8ls) · 11:23 · Transcript · [0:57 Process control system calls](https://www.youtube.com/watch?v=EavqupVh8ls&t=57s) · [3:40 File manipulation calls](https://www.youtube.com/watch?v=EavqupVh8ls&t=220s) · [5:13 Device management system calls](https://www.youtube.com/watch?v=EavqupVh8ls&t=313s) · [7:32 Information maintenance calls](https://www.youtube.com/watch?v=EavqupVh8ls&t=452s) · [8:49 Communication system calls](https://www.youtube.com/watch?v=EavqupVh8ls&t=529s)

Process control includes creating, replacing and waiting for tasks. File and device calls work through descriptors. Information calls retrieve process or system properties. Communication calls create channels. A single program usually uses several groups.

<details>
<summary>Example and reasoning</summary>

For a pipeline, the shell creates a pipe, starts children, arranges standard input and output, then waits. Identify which operations transfer bytes and which merely set up the channel.

</details>

### 11 · Programs above the kernel

[System Programs](https://www.youtube.com/watch?v=UWDzhz8MVqc) · 12:11 · Transcript · [2:13 File management programs](https://www.youtube.com/watch?v=UWDzhz8MVqc&t=133s) · [2:59 Status information programs](https://www.youtube.com/watch?v=UWDzhz8MVqc&t=179s) · [3:48 File modification tools](https://www.youtube.com/watch?v=UWDzhz8MVqc&t=228s) · [4:59 Programming language support](https://www.youtube.com/watch?v=UWDzhz8MVqc&t=299s) · [6:19 Program loading and execution](https://www.youtube.com/watch?v=UWDzhz8MVqc&t=379s) · [7:53 Communication systems](https://www.youtube.com/watch?v=UWDzhz8MVqc&t=473s) · [9:01 Application programs summary](https://www.youtube.com/watch?v=UWDzhz8MVqc&t=541s)

Utilities provide convenient file management, status reporting, editing, compilation, loading and communication. Their command syntax and formatting live in user space. A utility can combine many kernel operations into one result.

<details>
<summary>Example and reasoning</summary>

Compare `cat /proc/uptime` with `uptime`. The first exposes seconds in a kernel-provided virtual file. The second formats information for people and may also include users and load averages.

</details>

### 12 · Policy and mechanism

[Operating System Design & Implementation](https://www.youtube.com/watch?v=t_McsJ1RGQg) · 13:16 · Transcript · [0:22 Designing the system](https://www.youtube.com/watch?v=t_McsJ1RGQg&t=22s) · [1:45 User and system goals](https://www.youtube.com/watch?v=t_McsJ1RGQg&t=105s) · [4:23 Mechanisms and policies](https://www.youtube.com/watch?v=t_McsJ1RGQg&t=263s) · [9:07 Implementation considerations](https://www.youtube.com/watch?v=t_McsJ1RGQg&t=547s)

Mechanism describes what the system can do. Policy decides when and for whom. Separating them lets developers change priorities without rebuilding every low-level operation. Design also balances user convenience, reliability, portability and efficiency.

<details>
<summary>Example and reasoning</summary>

A timer can interrupt a running thread and a context switch can resume another. Choosing how long to let each run is scheduling policy. Shorter intervals can improve responsiveness while adding switching cost.

</details>

### 13 · Kernel organization

[Structures of Operating System](https://www.youtube.com/watch?v=XXPBl20J22w) · 19:27 · Transcript · [1:08 Simple OS structure](https://www.youtube.com/watch?v=XXPBl20J22w&t=68s) · [4:36 Monolithic OS structure](https://www.youtube.com/watch?v=XXPBl20J22w&t=276s) · [6:50 Layered OS approach](https://www.youtube.com/watch?v=XXPBl20J22w&t=410s) · [11:45 Microkernel approach](https://www.youtube.com/watch?v=XXPBl20J22w&t=705s) · [15:18 Modular OS design](https://www.youtube.com/watch?v=XXPBl20J22w&t=918s)

A monolithic kernel keeps many services in privileged space. Layers constrain dependencies. A microkernel moves more services into separate processes communicating by messages. Loadable modules let a kernel extend functionality dynamically.

<details>
<summary>Example and reasoning</summary>

A Linux driver module can be loaded separately but still runs with kernel privilege. A crash there can affect the host. A user-space service has stronger isolation but crossing its boundary may cost extra work.

</details>

### 14 · What does a VM isolate?

[Virtual Machines](https://www.youtube.com/watch?v=daDbY2iDmU0) · 11:23 · Transcript · [2:58 System models comparison](https://www.youtube.com/watch?v=daDbY2iDmU0&t=178s) · [5:59 Implementation details](https://www.youtube.com/watch?v=daDbY2iDmU0&t=359s) · [8:57 Benefits and software](https://www.youtube.com/watch?v=daDbY2iDmU0&t=537s)

A hypervisor presents virtual CPUs, memory and devices to a guest OS. Each guest runs a kernel and schedules its own tasks. The host or hypervisor must also schedule the virtual CPUs onto hardware.

<details>
<summary>Example and reasoning</summary>

Two VMs can test different kernels on one server. Ordinary Linux containers share a kernel and isolate process views through namespaces. A guest may appear busy while its vCPU is waiting for physical CPU time.

</details>

### 15 · From firmware to services

[Operating System Generation and System Boot](https://www.youtube.com/watch?v=wD0PrF3fGSY) · 12:11 · Transcript · [1:12 General purpose OS design](https://www.youtube.com/watch?v=wD0PrF3fGSY&t=72s) · [2:35 System generation process](https://www.youtube.com/watch?v=wD0PrF3fGSY&t=155s) · [5:34 Introduction to booting](https://www.youtube.com/watch?v=wD0PrF3fGSY&t=334s) · [6:34 Bootstrap loader function](https://www.youtube.com/watch?v=wD0PrF3fGSY&t=394s) · [7:25 ROM and firmware](https://www.youtube.com/watch?v=wD0PrF3fGSY&t=445s) · [11:00 System running state](https://www.youtube.com/watch?v=wD0PrF3fGSY&t=660s)

System generation tailors an OS to hardware and required features. At boot, firmware selects a boot path, a loader places the kernel in memory and the kernel initializes essential devices. A typical Linux initramfs helps locate the real root filesystem.

<details>
<summary>Example and reasoning</summary>

If firmware finds the loader but Linux cannot mount root, inspect the configured root device and early storage drivers. If root mounts and a service fails, investigate the service manager and logs further along the path.

</details>

#### Lab 2

```bash
type cd
type -a ls
ps -p 1 -o pid,comm
cat /proc/uptime
```

Identify the shell built-in and PID 1. Inside a container PID 1 may be an application.

[Back to contents](#contents)

## Processes


```mermaid
flowchart TD
    n0["New"] --> n1["Ready"] --> n2["Running"] --> n3["Exited"]
    n2 --> n4["Waiting for I/O"] --> n1
    n2 --> n5["Preempted"] --> n1
```


### 16 · Process versus thread

[Process Management (Processes and Threads)](https://www.youtube.com/watch?v=OrM7nZcxXZU) · 7:32 · Transcript · [3:17 Understanding threads](https://www.youtube.com/watch?v=OrM7nZcxXZU&t=197s) · [4:32 Visualizing processes](https://www.youtube.com/watch?v=OrM7nZcxXZU&t=272s) · [5:57 Exploring threads](https://www.youtube.com/watch?v=OrM7nZcxXZU&t=357s)

A program is stored code. A process is an executing instance with an address space and resources. Each thread has a separate instruction position, registers and stack. Threads in one process normally share code, heap and open descriptors.

<details>
<summary>Example and reasoning</summary>

Launch the same executable twice and each process can have a separate counter. Start two threads in one instance and updates to a shared counter need coordination.

</details>

### 17 · Where is a task waiting?

[Process State](https://www.youtube.com/watch?v=jZ_6PXoaoxo) · 8:53 · Transcript · [1:06 Types of process states](https://www.youtube.com/watch?v=jZ_6PXoaoxo&t=66s) · [4:04 State transition diagram](https://www.youtube.com/watch?v=jZ_6PXoaoxo&t=244s)

New work becomes ready when admitted. Dispatch moves it to running. Blocking sends it to a wait state. Completion returns it to ready. Preemption also returns a running task to ready. Exit ends execution.

<details>
<summary>Example and reasoning</summary>

A web worker waiting for a socket cannot use another CPU yet. Once data arrives it can compete for execution. Linux ps combines runnable and running in R, so R alone does not prove the task is on a core.

</details>

### 18 · What must survive a pause?

[Process Control Block](https://www.youtube.com/watch?v=4s2MKuVYKV8) · 7:02 · Transcript · [1:13 Core PCB components](https://www.youtube.com/watch?v=4s2MKuVYKV8&t=73s) · [2:26 Process execution data](https://www.youtube.com/watch?v=4s2MKuVYKV8&t=146s) · [3:52 Resource management info](https://www.youtube.com/watch?v=4s2MKuVYKV8&t=232s) · [5:59 I/O status and conclusion](https://www.youtube.com/watch?v=4s2MKuVYKV8&t=359s)

A process control block is a textbook model of kernel bookkeeping. It records identity, state, saved CPU context, scheduling information, memory mappings, accounting and I/O references. Real kernels may distribute these across several structures.

<details>
<summary>Example and reasoning</summary>

Imagine restoring registers but using another process’s page tables. The same virtual address could name unrelated memory. Inspect `/proc/$$/status` for a partial user-visible view of the current shell.

</details>

### 19 · Which queue matters?

[Process Scheduling](https://www.youtube.com/watch?v=2h3eWaPx8SA) · 11:19 · Transcript

The ready queue contains work eligible for CPU service. Device queues represent pending I/O. Long-term admission controls the workload mix, short-term scheduling selects runnable work and medium-term scheduling can temporarily suspend work in the textbook model.

<details>
<summary>Example and reasoning</summary>

A job can leave the CPU to issue I/O, wait for a child or be preempted. Only the preempted job is immediately runnable in all ordinary cases. A large disk backlog can coexist with idle cores.

</details>

### 20 · Context switching

[Context Switch](https://www.youtube.com/watch?v=vTgccrbYHYs) · 10:34 · Transcript · [1:40 Understanding context](https://www.youtube.com/watch?v=vTgccrbYHYs&t=100s) · [2:59 Real life example](https://www.youtube.com/watch?v=vTgccrbYHYs&t=179s) · [4:48 PCB and context switching](https://www.youtube.com/watch?v=vTgccrbYHYs&t=288s) · [6:20 Context switch process](https://www.youtube.com/watch?v=vTgccrbYHYs&t=380s) · [7:33 Switching overhead and speed](https://www.youtube.com/watch?v=vTgccrbYHYs&t=453s)

The kernel saves the outgoing execution context and restores an incoming one. Changing address spaces can add translation costs. A switch can also disturb caches, so overhead continues after the first instruction resumes.

<details>
<summary>Example and reasoning</summary>

A thread blocking on a pipe switches voluntarily. A scheduler interrupting a runnable thread may cause an involuntary switch. Compare both counters in the status file. One interrupt need not cause one switch.

</details>

### 21 · Creating a process

[Operation on Processes – Process Creation](https://www.youtube.com/watch?v=pSW9d3Oaie8) · 12:15 · Transcript · [2:22 Solaris process tree example](https://www.youtube.com/watch?v=pSW9d3Oaie8&t=142s) · [8:13 Execution and address space](https://www.youtube.com/watch?v=pSW9d3Oaie8&t=493s)

A parent creates a child with a distinct process identity. Parent and child may run concurrently, or the parent can wait. On Linux fork initially gives the child a logically separate address space, often implemented with copy-on-write.

<details>
<summary>Example and reasoning</summary>

A shell starts a utility and waits for its exit status. For a background job the shell can accept another command immediately. Use PID and PPID to trace the relationship, even when command names match.

</details>

### 22 · Termination and exit status

[Operation on Processes – Process Termination](https://www.youtube.com/watch?v=SFc3jt8t5rU) · 9:16 · Transcript · [2:56 Termination by parent](https://www.youtube.com/watch?v=SFc3jt8t5rU&t=176s) · [5:04 Reasons for terminating children](https://www.youtube.com/watch?v=SFc3jt8t5rU&t=304s)

Normal exit supplies a status. A signal can also end a process. A terminated child may remain as a zombie until its parent collects the result. An orphan is a still-existing process whose parent exited and which is adopted by a reaper.

<details>
<summary>Example and reasoning</summary>

A zombie has already stopped executing. Investigate the parent’s wait logic. Parent termination does not universally terminate children, so check the OS and supervisor policy before assuming cascading termination.

</details>

#### Lab 3

```bash
sleep 3 &
child=$!
ps -o pid,ppid,stat,comm -p "$$,$child"
wait "$child"
echo "$?"
```

Look for S on sleep and the shell PID as its parent. A normal completed sleep returns zero.

[Back to contents](#contents)

## Communication


```mermaid
flowchart TD
    n0["Client"] --> n1["Encode request"] --> n2["Network"] --> n3["Server"] --> n4["Record result"]
    n4 --> n5["Reply"] --> n0
    n4 --> n6["Lost reply"] --> n7["Timeout"] --> n8["Retry with same ID"] --> n3
```


### 23 · Why cooperate?

[Interprocess Communication](https://www.youtube.com/watch?v=dJuYKfR8vec) · 12:49 · Transcript · [0:23 Independent processes](https://www.youtube.com/watch?v=dJuYKfR8vec&t=23s) · [1:28 Cooperating processes](https://www.youtube.com/watch?v=dJuYKfR8vec&t=88s) · [2:58 Reasons for cooperation](https://www.youtube.com/watch?v=dJuYKfR8vec&t=178s) · [6:49 IPC mechanisms overview](https://www.youtube.com/watch?v=dJuYKfR8vec&t=409s) · [7:50 Shared memory model](https://www.youtube.com/watch?v=dJuYKfR8vec&t=470s) · [9:07 Message passing model](https://www.youtube.com/watch?v=dJuYKfR8vec&t=547s)

Separate tasks can share information, split computation or isolate responsibilities. Shared memory lets peers access the same region. Message passing exchanges discrete messages through a channel. Both approaches need an agreement about ownership and ordering.

<details>
<summary>Example and reasoning</summary>

A log collector can accept records over a socket from independent services. A local image pipeline might instead share large pixel buffers and send small messages indicating which buffer is ready.

</details>

### 24 · Producer and consumer

[Shared Memory Systems](https://www.youtube.com/watch?v=uHtzOFwgD74) · 14:30 · Transcript · [5:38 Producer-consumer problem](https://www.youtube.com/watch?v=uHtzOFwgD74&t=338s) · [7:47 Shared memory solution](https://www.youtube.com/watch?v=uHtzOFwgD74&t=467s) · [10:32 Bounded and unbounded buffers](https://www.youtube.com/watch?v=uHtzOFwgD74&t=632s)

A producer inserts items into a shared buffer. A consumer removes them. In a circular array, advance each position modulo capacity. The implementation must distinguish empty from full and publish data before announcing availability.

<details>
<summary>Example and reasoning</summary>

With four slots and one reserved slot, empty means in equals out and full means the next in equals out. Only three items fit. A synchronized count can instead distinguish all four occupied slots from zero.

</details>

### 25 · Message size and link design

[Message Passing Systems (Part 1)](https://www.youtube.com/watch?v=LuuSXWkDJOo) · 10:40 · Transcript · [0:39 Message passing concepts](https://www.youtube.com/watch?v=LuuSXWkDJOo&t=39s) · [3:34 Operations of IPC](https://www.youtube.com/watch?v=LuuSXWkDJOo&t=214s) · [4:22 Fixed vs variable messages](https://www.youtube.com/watch?v=LuuSXWkDJOo&t=262s) · [7:50 Link implementation](https://www.youtube.com/watch?v=LuuSXWkDJOo&t=470s)

Send and receive operations hide how data is transported. Fixed-size records simplify allocation but can waste space. Variable lengths fit the payload but require framing and length validation. Decide which peers share the link and whether it is bidirectional.

<details>
<summary>Example and reasoning</summary>

A 1 KiB fixed slot carrying a 60-byte alert leaves 964 bytes unused. A length-prefixed stream saves that space but a receiver may need multiple reads to reconstruct one record.

</details>

### 26 · Who is the recipient?

[Message Passing Systems (Part 2)](https://www.youtube.com/watch?v=S3mS8MR7bUY) · 23:00 · Instructor outline

Direct addressing names a peer. With symmetric naming both parties specify one another. An asymmetric receive can accept any sender and return its identity. Indirect communication uses a mailbox, so peers only need to agree on its name.

<details>
<summary>Example and reasoning</summary>

Two workers receive jobs from one mailbox. Specify whether one worker consumes each item or every subscriber gets a copy. Sharing a mailbox alone does not define broadcast behavior.

</details>

### 27 · What happens when the receiver is slow?

[Message Passing Systems (Part 3)](https://www.youtube.com/watch?v=fViAyFLOYxU) · 14:00 · Instructor outline

A blocking call waits for a specified condition. A nonblocking call returns control immediately with a result or a would-block indication. A zero-capacity channel pairs sender and receiver. A bounded queue absorbs bursts until it fills.

<details>
<summary>Example and reasoning</summary>

If 12 jobs arrive each second and only 10 leave, an initially empty 20-slot queue fills in about 10 seconds. Then the system must block, reject or shed work. An unbounded model hides memory limits.

</details>

### 28 · Socket endpoints

[Sockets in Operating System](https://www.youtube.com/watch?v=uagKTbohimU) · 11:31 · Transcript · [0:36 Defining socket endpoints](https://www.youtube.com/watch?v=uagKTbohimU&t=36s) · [2:18 Client-server communication](https://www.youtube.com/watch?v=uagKTbohimU&t=138s) · [4:02 Well-known ports and services](https://www.youtube.com/watch?v=uagKTbohimU&t=242s) · [6:25 Visualizing socket connection](https://www.youtube.com/watch?v=uagKTbohimU&t=385s)

A network socket provides an endpoint. A TCP server binds an address and port, listens and accepts connections. Each accepted connection has distinct local and remote endpoint information. The listening socket can keep accepting.

<details>
<summary>Example and reasoning</summary>

Two clients can use the same server port because their source addresses or ports differ. TCP is a byte stream. A single send may require multiple reads, so the application needs record boundaries.

</details>

### 29 · Remote procedure calls

[Remote Procedure Calls (RPC)](https://www.youtube.com/watch?v=QmhTjsOOrlw) · 14:32 · Transcript · [2:00 RPC vs IPC mechanisms](https://www.youtube.com/watch?v=QmhTjsOOrlw&t=120s) · [3:45 RPC message structure](https://www.youtube.com/watch?v=QmhTjsOOrlw&t=225s) · [6:01 Function execution and return](https://www.youtube.com/watch?v=QmhTjsOOrlw&t=361s) · [7:51 Client stub overview](https://www.youtube.com/watch?v=QmhTjsOOrlw&t=471s) · [9:03 Parameter marshaling](https://www.youtube.com/watch?v=QmhTjsOOrlw&t=543s) · [10:54 RPC workflow and next steps](https://www.youtube.com/watch?v=QmhTjsOOrlw&t=654s)

A client stub encodes a procedure identifier and arguments. The server stub decodes them, invokes local code and encodes a reply. This marshaling converts language-level values into an agreed representation.

<details>
<summary>Example and reasoning</summary>

A call to retrieve a build status sends a build ID. Sending a raw memory pointer would be meaningless in the other address space. Define how a missing build or unavailable server appears to the caller.

</details>

### 30 · Why a timeout is ambiguous

[Issues in RPC & How They're Resolved](https://www.youtube.com/watch?v=jH3RezOHROU) · 18:49 · Transcript · [0:29 Data representation issues](https://www.youtube.com/watch?v=jH3RezOHROU&t=29s) · [2:03 Data resolution mechanism](https://www.youtube.com/watch?v=jH3RezOHROU&t=123s) · [4:04 Network errors and failures](https://www.youtube.com/watch?v=jH3RezOHROU&t=244s) · [5:08 Exactly-once execution](https://www.youtube.com/watch?v=jH3RezOHROU&t=308s) · [8:10 Binding and port identification](https://www.youtube.com/watch?v=jH3RezOHROU&t=490s) · [9:37 Static port binding](https://www.youtube.com/watch?v=jH3RezOHROU&t=577s) · [10:49 Dynamic binding via daemon](https://www.youtube.com/watch?v=jH3RezOHROU&t=649s) · [13:06 RPC execution workflow](https://www.youtube.com/watch?v=jH3RezOHROU&t=786s)

Peers must agree on byte order, types and how to locate the service. If the request or reply disappears, a timeout alone cannot establish whether a change occurred. Retries can repeat an operation.

<details>
<summary>Example and reasoning</summary>

A build starts but its reply is lost. Reuse a unique request ID and have the server record it atomically with the result. A retry can return the recorded build ID. A retry loop alone cannot guarantee exactly-once effects.

</details>

#### Lab 4

```bash
printf 'ok\nok\nfailed\n' | sort | uniq -c
```

Each pipe connects a writer to a reader. Expect two ok records and one failed record. If input is unsorted, uniq only combines adjacent matches.

[Back to contents](#contents)

## Threads


```mermaid
flowchart TD
    n0["Process"] --> n1["Shared heap"]
    n0 --> n2["Shared descriptors"]
    n0 --> n3["Thread A"] --> n4["Stack A"]
    n0 --> n5["Thread B"] --> n6["Stack B"]
```


### 31 · Responsiveness and parallelism

[Introduction to Threads](https://www.youtube.com/watch?v=LOfGJcVnvAk) · 14:06 · Transcript · [6:43 Benefits of multithreading](https://www.youtube.com/watch?v=LOfGJcVnvAk&t=403s) · [7:15 Detailed advantages](https://www.youtube.com/watch?v=LOfGJcVnvAk&t=435s)

A worker thread can wait on a slow operation while the interface remains responsive. Sharing resources can make thread creation cheaper than creating independent processes. Parallel speedup requires runnable work and execution resources.

<details>
<summary>Example and reasoning</summary>

Four threads updating one global structure under a single long lock may execute most work serially. Measure time waiting for the lock before increasing the pool size.

</details>

### 32 · User threads, kernel threads and SMT

[Multithreading Models & Hyperthreading](https://www.youtube.com/watch?v=HW2Wcx-ktsc) · 17:57 · Transcript · [0:24 Types of threads and models](https://www.youtube.com/watch?v=HW2Wcx-ktsc&t=24s) · [2:15 Many-to-one model](https://www.youtube.com/watch?v=HW2Wcx-ktsc&t=135s) · [5:08 One-to-one model](https://www.youtube.com/watch?v=HW2Wcx-ktsc&t=308s) · [8:40 Many-to-many model](https://www.youtube.com/watch?v=HW2Wcx-ktsc&t=520s) · [11:31 Hyper-threading technology](https://www.youtube.com/watch?v=HW2Wcx-ktsc&t=691s) · [14:42 System hyper-threading check](https://www.youtube.com/watch?v=HW2Wcx-ktsc&t=882s)

Many-to-one maps several user threads to one kernel thread, limiting CPU parallelism. One-to-one exposes each to the kernel. Many-to-many multiplexes user tasks across several kernel threads. Simultaneous multithreading exposes logical CPUs sharing physical resources.

<details>
<summary>Example and reasoning</summary>

A host showing 16 logical CPUs may have eight cores with two hardware threads each. Check topology with lscpu. Do not assume two logical threads double throughput when both compete for the same execution units.

</details>

### 33 · What fork and exec return

[fork() and exec() System Calls](https://www.youtube.com/watch?v=IFEFVXvjiHY) · 20:34 · Transcript · [1:26 Understanding fork()](https://www.youtube.com/watch?v=IFEFVXvjiHY&t=86s) · [2:23 Understanding exec()](https://www.youtube.com/watch?v=IFEFVXvjiHY&t=143s) · [4:01 Demonstrating fork() in C](https://www.youtube.com/watch?v=IFEFVXvjiHY&t=241s) · [8:40 Analyzing multiple forks](https://www.youtube.com/watch?v=IFEFVXvjiHY&t=520s) · [12:08 Demonstrating exec() in C](https://www.youtube.com/watch?v=IFEFVXvjiHY&t=728s)

A successful fork returns zero in the child and the child PID in the parent. Failure returns minus one in the caller. Successful exec replaces the current program image and keeps the PID. It never returns to the old code.

<details>
<summary>Example and reasoning</summary>

If every process reaches two unconditional successful forks, the count grows from one to two to four. Three children were created overall. An exec before the second fork could change this result.

</details>

### 34 · Fork in a multithreaded process

[Threading Issues [fork() & exec() System Calls]](https://www.youtube.com/watch?v=o2Sf0GHWpmk) · 10:01 · Transcript · [1:12 Fork system call issue](https://www.youtube.com/watch?v=o2Sf0GHWpmk&t=72s) · [2:16 Solutions for fork issues](https://www.youtube.com/watch?v=o2Sf0GHWpmk&t=136s) · [3:50 Exec system call behavior](https://www.youtube.com/watch?v=o2Sf0GHWpmk&t=230s) · [5:17 Selecting the right fork](https://www.youtube.com/watch?v=o2Sf0GHWpmk&t=317s) · [6:20 Scenarios for fork usage](https://www.youtube.com/watch?v=o2Sf0GHWpmk&t=380s)

On POSIX systems the calling thread is the only thread copied into the child. Memory may contain a mutex held by a thread that no longer exists there. Successful exec replaces the image and removes the old threads.

<details>
<summary>Example and reasoning</summary>

Suppose a logging thread owns a lock when another thread forks. Logging immediately in the child might wait forever. Restrict the child to async-signal-safe operations until exec, or use an appropriate spawn interface.

</details>

### 35 · Cancelling work safely

[Threading Issues (Thread Cancellation)](https://www.youtube.com/watch?v=wNns0kIDC68) · 10:33 · Transcript · [0:38 Examples of cancellation](https://www.youtube.com/watch?v=wNns0kIDC68&t=38s) · [3:10 Thread cancellation types](https://www.youtube.com/watch?v=wNns0kIDC68&t=190s) · [3:41 Cancellation methods](https://www.youtube.com/watch?v=wNns0kIDC68&t=221s) · [5:31 Challenges in cancellation](https://www.youtube.com/watch?v=wNns0kIDC68&t=331s) · [8:35 Deferred cancellation benefits](https://www.youtube.com/watch?v=wNns0kIDC68&t=515s)

Asynchronous cancellation can stop a thread mid-update. Deferred cancellation waits for a cancellation point where cleanup can be arranged. A cancellation request and actual termination are separate events.

<details>
<summary>Example and reasoning</summary>

A worker owns an output file and a queue slot. Arrange cleanup for both, finish or discard partial output, then acknowledge cancellation. A cooperative stop flag needs synchronization and a way to wake blocked workers.

</details>

#### Lab 5

```bash
ps -L -p "$$" -o pid,tid,nlwp,comm
grep -E "Threads|ctxt_switches" /proc/$$/status
```

Compare PID with thread ID. A simple shell often has one thread. The context switch counts are cumulative.

[Back to contents](#contents)

## Scheduling decisions


```mermaid
flowchart TD
    n0["Arrival"] --> n1["Ready queue"] --> n2["Dispatcher"] --> n3["CPU"]
    n3 --> n4["Blocked"] --> n1
    n3 --> n5["Quantum expires"] --> n1
    n3 --> n6["Done"]
```


### 36 · Why schedule?

[Introduction to CPU Scheduling](https://www.youtube.com/watch?v=EWkQl0n0w5M) · 10:14 · Transcript · [1:25 Course topics overview](https://www.youtube.com/watch?v=EWkQl0n0w5M&t=85s) · [2:34 Single vs multi-processing](https://www.youtube.com/watch?v=EWkQl0n0w5M&t=154s) · [5:50 Maximizing CPU utilization](https://www.youtube.com/watch?v=EWkQl0n0w5M&t=350s)

The CPU scheduler chooses from runnable work. Multiprogramming lets another task use the CPU while one blocks. Multiple cores increase available service, but each still needs an eligible task to run.

<details>
<summary>Example and reasoning</summary>

A four-core server has one runnable thread and 30 sleeping threads. At most one core can execute that thread at once. High process count alone says little about CPU demand.

</details>

### 37 · CPU bursts and I/O bursts

[CPU and I/O Burst Cycles](https://www.youtube.com/watch?v=pVzb3TUcDLo) · 8:16 · Transcript · [1:04 Understanding process states](https://www.youtube.com/watch?v=pVzb3TUcDLo&t=64s) · [3:00 Process execution cycle](https://www.youtube.com/watch?v=pVzb3TUcDLo&t=180s) · [5:15 Example of burst cycles](https://www.youtube.com/watch?v=pVzb3TUcDLo&t=315s)

Execution often alternates between computation and waiting. CPU-bound work tends to have long compute bursts. Interactive or I/O-heavy work often has many short bursts. A scheduler chooses the next burst, rarely knowing the remaining lifetime.

<details>
<summary>Example and reasoning</summary>

A log parser reads, parses, then writes. If the read hits cache, the apparent CPU burst can lengthen. The workload classification can change with operating conditions.

</details>

### 38 · Who can interrupt a running job?

[Preemptive and Non-Preemptive Scheduling](https://www.youtube.com/watch?v=4DhFmL-6SDA) · 18:57 · Transcript · [0:39 The CPU scheduler](https://www.youtube.com/watch?v=4DhFmL-6SDA&t=39s) · [2:12 The dispatcher](https://www.youtube.com/watch?v=4DhFmL-6SDA&t=132s) · [4:12 Scheduling circumstances](https://www.youtube.com/watch?v=4DhFmL-6SDA&t=252s) · [8:34 Making scheduling choices](https://www.youtube.com/watch?v=4DhFmL-6SDA&t=514s) · [13:50 Pre-emptive vs non-pre-emptive](https://www.youtube.com/watch?v=4DhFmL-6SDA&t=830s)

The scheduler selects the next job. The dispatcher performs the handoff. Blocking and exit require a new choice if work exists. A timer or newly ready task can also trigger a choice in a preemptive system.

<details>
<summary>Example and reasoning</summary>

A long job runs at time zero and a high-priority job wakes at time two. With preemption the new task may run immediately. Without it the current task can continue until it blocks or finishes.

</details>

### 39 · Five ways to judge a schedule

[Scheduling Criteria](https://www.youtube.com/watch?v=bWHFY8-rL5I) · 13:35 · Transcript · [1:15 CPU utilization](https://www.youtube.com/watch?v=bWHFY8-rL5I&t=75s) · [3:09 Throughput](https://www.youtube.com/watch?v=bWHFY8-rL5I&t=189s) · [4:16 Turnaround time](https://www.youtube.com/watch?v=bWHFY8-rL5I&t=256s) · [6:36 Waiting time](https://www.youtube.com/watch?v=bWHFY8-rL5I&t=396s) · [9:01 Response time](https://www.youtube.com/watch?v=bWHFY8-rL5I&t=541s)

Utilization measures the busy fraction. Throughput counts completions per unit time. Turnaround measures arrival to finish. Response measures arrival to first service in these exercises. Waiting sums ready-queue time.

<details>
<summary>Example and reasoning</summary>

A job arrives at 2, starts at 5, uses 4 CPU units and completes at 12. Response is 3 and turnaround is 10. Without I/O, waiting is 6. If it also blocked for 2, ready waiting falls to 4.

</details>

#### Lab 6

```bash
ps -eo pid,stat,pcpu,comm --sort=-pcpu | head
```

Read state and CPU together. The percentage is a lifetime average in this ps view. A sleeping task may have used significant CPU earlier.

[Back to contents](#contents)

## Scheduling practice


```mermaid
flowchart TD
    n0["Ready jobs"] --> n1["Arrival order"] --> n2["FCFS"]
    n0 --> n3["Predicted burst"] --> n4["SJF"]
    n3 --> n5["Recheck on arrival"] --> n6["SRTF"]
    n0 --> n7["Time slices"] --> n8["Round robin"]
    n0 --> n9["Rank"] --> n10["Priority scheduling"]
```


**Calculation sheet**  Assume one CPU, no I/O and zero switch cost unless specified. Break equal ranks by arrival order.

| Measure | Calculation |
|---|---|
| Turnaround | Last finish − arrival |
| Response | First start − arrival |
| Ready waiting | Turnaround − CPU burst |
| Mean | Sum over jobs ÷ number of jobs |

### 40 · First come, first served

[Scheduling Algorithms - First Come First Served (FCFS)](https://www.youtube.com/watch?v=7DoP1L9nAAs) · 17:00 · Transcript · [1:09 Implementing FCFS with FIFO](https://www.youtube.com/watch?v=7DoP1L9nAAs&t=69s) · [3:06 FCFS queue mechanics](https://www.youtube.com/watch?v=7DoP1L9nAAs&t=186s) · [5:16 Performance example 1](https://www.youtube.com/watch?v=7DoP1L9nAAs&t=316s) · [9:30 Performance example 2](https://www.youtube.com/watch?v=7DoP1L9nAAs&t=570s) · [12:19 FCFS drawbacks](https://www.youtube.com/watch?v=7DoP1L9nAAs&t=739s)

FCFS uses a FIFO ready queue. Once dispatched, a burst runs to completion or blocking. A long job at the front can delay many short jobs, producing a convoy effect.

<details>
<summary>Example and reasoning</summary>

For simultaneous arrivals with bursts 8, 2 and 1 in that order, waits are 0, 8 and 10. The average is 6. Reverse the order and the waits become 0, 1 and 3, averaging 1.33.

</details>

### 41 · FCFS with staggered arrivals

[First Come First Served Scheduling (Solved Problem 1)](https://www.youtube.com/watch?v=VSMAjMfJ6KQ) · 18:50 · Transcript · [1:29 Problem scenario](https://www.youtube.com/watch?v=VSMAjMfJ6KQ&t=89s) · [2:28 Constructing the Gantt chart](https://www.youtube.com/watch?v=VSMAjMfJ6KQ&t=148s) · [8:30 Calculating process metrics](https://www.youtube.com/watch?v=VSMAjMfJ6KQ&t=510s) · [16:28 Average times and conclusion](https://www.youtube.com/watch?v=VSMAjMfJ6KQ&t=988s)

Sort by arrival. Each start is the larger of arrival and the previous finish. Add the burst to get completion, then subtract arrival to get turnaround. Include idle gaps explicitly. The lecture reports a mean wait of 4.4 units.

<details>
<summary>Example and reasoning</summary>

Practice with A arriving at 0 for 3 units, B at 1 for 2 and C at 7 for 1. A finishes at 3 and B at 5. CPU is idle until 7. C finishes at 8. Waits are 0, 2 and 0.

</details>

### 42 · FCFS with overhead

[First Come First Served Scheduling (Solved Problem 2)](https://www.youtube.com/watch?v=8-BUGte27sk) · 9:58 · Transcript · [1:04 Defining scheduling overhead](https://www.youtube.com/watch?v=8-BUGte27sk&t=64s) · [2:40 Constructing the Gantt chart](https://www.youtube.com/watch?v=8-BUGte27sk&t=160s) · [7:08 Calculating algorithm efficiency](https://www.youtube.com/watch?v=8-BUGte27sk&t=428s)

Separate useful execution from scheduling cost and idle time. The lecture gives 17 useful units over 23 elapsed units. Efficiency is 17 ÷ 23 × 100, approximately 73.91%.

<details>
<summary>Example and reasoning</summary>

Count how many overhead intervals the question specifies. Six jobs have five boundaries between adjacent jobs. A cost before the first job can add another interval. Draw it explicitly instead of assuming a fixed count.

</details>

### 43 · Shortest job first

[Scheduling Algorithms - Shortest Job First (SJF)](https://www.youtube.com/watch?v=t0g9b3SJECg) · 28:47 · Transcript · [0:16 Understanding SJF principles](https://www.youtube.com/watch?v=t0g9b3SJECg&t=16s) · [2:11 Tie breaking and types](https://www.youtube.com/watch?v=t0g9b3SJECg&t=131s) · [3:50 Scheduling burst definition](https://www.youtube.com/watch?v=t0g9b3SJECg&t=230s) · [5:42 Non-preemptive SJF example](https://www.youtube.com/watch?v=t0g9b3SJECg&t=342s) · [12:04 Preemptive SJF example](https://www.youtube.com/watch?v=t0g9b3SJECg&t=724s) · [19:45 Calculating waiting time](https://www.youtube.com/watch?v=t0g9b3SJECg&t=1185s) · [25:28 SJF challenges and limitations](https://www.youtube.com/watch?v=t0g9b3SJECg&t=1528s)

Nonpreemptive SJF chooses the shortest predicted next burst among ready jobs. Shortest remaining time first, or SRTF, reconsiders the running job at arrivals. Burst lengths usually require estimates. Long work can starve under repeated short arrivals.

<details>
<summary>Example and reasoning</summary>

A starts with 8 units. B arrives at time 2 needing 3. A has 6 left. SRTF runs B from 2 to 5, then A until 11. Nonpreemptive SJF lets A finish at 8 before B starts.

</details>

### 44 · SRTF waiting time

[Shortest Job First Scheduling (Solved Problem 1)](https://www.youtube.com/watch?v=lpM14aWgl3Q) · 11:59 · Transcript · [2:05 Plotting the gantt chart](https://www.youtube.com/watch?v=lpM14aWgl3Q&t=125s) · [8:25 Calculating waiting times](https://www.youtube.com/watch?v=lpM14aWgl3Q&t=505s) · [11:07 Final average waiting time](https://www.youtube.com/watch?v=lpM14aWgl3Q&t=667s)

At every arrival, subtract only the service the running job received. Compare remaining times, draw segments and mark the final completion of each job. The lecture’s GATE 2014 example gives a mean wait of 5.5 ms.

<details>
<summary>Example and reasoning</summary>

In the previous two-job SRTF trace, A waits from 2 to 5 and B starts immediately. Average wait is 1.5. A’s response was zero, which shows why first-start delay is insufficient.

</details>

### 45 · SRTF turnaround

[Shortest Job First Scheduling (Solved Problem 2)](https://www.youtube.com/watch?v=ypOnf9mnFYg) · 11:38 · Transcript · [1:47 Constructing the Gantt chart](https://www.youtube.com/watch?v=ypOnf9mnFYg&t=107s) · [7:42 Calculating turnaround time](https://www.youtube.com/watch?v=ypOnf9mnFYg&t=462s)

Read each job’s last endpoint and subtract its own arrival. Average those differences. The lecture’s GATE 2016 example gives 8.25 ms mean turnaround. Counting endpoints alone would include time before arrival.

<details>
<summary>Example and reasoning</summary>

In the two-job trace, A takes 11 from arrival to finish and B takes 5 − 2 = 3. Mean turnaround is 7. Check that 7 minus the mean burst of 5.5 equals the mean wait of 1.5.

</details>

### 46 · Priority and aging

[Scheduling Algorithms - Priority Scheduling](https://www.youtube.com/watch?v=yKD3pcFvGmY) · 17:11 · Transcript · [0:39 Priority scheduling concepts](https://www.youtube.com/watch?v=yKD3pcFvGmY&t=39s) · [3:10 Preemptive and nonpreemptive](https://www.youtube.com/watch?v=yKD3pcFvGmY&t=190s) · [5:13 Priority scheduling example](https://www.youtube.com/watch?v=yKD3pcFvGmY&t=313s) · [10:46 Starvation problem](https://www.youtube.com/watch?v=yKD3pcFvGmY&t=646s) · [12:55 Aging solution](https://www.youtube.com/watch?v=yKD3pcFvGmY&t=775s)

Read which direction means higher priority. Choose only among arrived jobs and decide whether a higher priority arrival preempts. Aging gradually improves the priority of jobs that have waited a long time.

<details>
<summary>Example and reasoning</summary>

If smaller values win, a waiting job at 8 can move toward 1 over time. If higher numbers win, that update must run in the opposite direction. Define a tie-breaker for equal priorities.

</details>

### 47 · Preemptive priority

[Priority Scheduling (Solved Problem 1)](https://www.youtube.com/watch?v=Z2KsfhEJOFA) · 15:58 · Transcript · [2:58 Gantt chart construction](https://www.youtube.com/watch?v=Z2KsfhEJOFA&t=178s) · [11:07 Calculating average waiting time](https://www.youtube.com/watch?v=Z2KsfhEJOFA&t=667s)

Re-evaluate the ready set at each arrival and completion. A job interrupted twice can have three separate waiting periods including its initial wait. Use completion minus arrival minus burst to check the total when there is no I/O.

<details>
<summary>Example and reasoning</summary>

The lecture’s five waits are 38, 0, 37, 28 and 42 ms. Add to get 145 and divide by 5 for 29 ms. Zero means the job had no ready delay, even though it consumed CPU.

</details>

### 48 · Nonpreemptive priority

[Priority Scheduling (Solved Problem 2)](https://www.youtube.com/watch?v=gHKSmz-W0x0) · 13:57 · Transcript · [1:49 Creating the Gantt chart](https://www.youtube.com/watch?v=gHKSmz-W0x0&t=109s) · [8:07 Calculating process times](https://www.youtube.com/watch?v=gHKSmz-W0x0&t=487s) · [9:20 Turnaround and waiting time](https://www.youtube.com/watch?v=gHKSmz-W0x0&t=560s) · [12:35 Final calculations](https://www.youtube.com/watch?v=gHKSmz-W0x0&t=755s)

Here higher numbers win. Select a job only when the current burst finishes. An urgent arrival joins the queue. Re-sorting the running job at every arrival would solve a different problem.

<details>
<summary>Example and reasoning</summary>

The five waits total 0 + 11 + 9 + 1 + 5 = 26 ms. Mean wait is 5.2 ms. Total turnaround is 41 ms, averaging 8.2 ms. The implied average burst is 3 ms.

</details>

### 49 · Round robin

[Scheduling Algorithms - Round Robin Scheduling](https://www.youtube.com/watch?v=YzBBJYfwdi8) · 15:16 · Transcript · [0:22 Round-robin basics](https://www.youtube.com/watch?v=YzBBJYfwdi8&t=22s) · [1:02 How round-robin works](https://www.youtube.com/watch?v=YzBBJYfwdi8&t=62s) · [2:15 Circular queue visualization](https://www.youtube.com/watch?v=YzBBJYfwdi8&t=135s) · [5:32 Algorithm implementation](https://www.youtube.com/watch?v=YzBBJYfwdi8&t=332s) · [8:06 Handling process completion](https://www.youtube.com/watch?v=YzBBJYfwdi8&t=486s) · [11:57 Scheduling mechanics](https://www.youtube.com/watch?v=YzBBJYfwdi8&t=717s) · [12:40 Time quantum considerations](https://www.youtube.com/watch?v=YzBBJYfwdi8&t=760s)

Give the head job at most one quantum. Move an unfinished runnable job to the tail, remove a completed one and let blocked work wait elsewhere. A very large quantum approaches FCFS. A tiny one increases handoff costs.

<details>
<summary>Example and reasoning</summary>

With quantum 2, A needing 5 and B needing 3, both present at zero, the order is A 0–2, B 2–4, A 4–6, B 6–7, A 7–8. A short final slice uses only the remaining time.

</details>

| Time | CPU | Remaining A | Remaining B |
|---|---|---|---|
| 0–2 | A | 3 | 3 |
| 2–4 | B | 3 | 1 |
| 4–6 | A | 1 | 1 |
| 6–7 | B | 1 | 0 |
| 7–8 | A | 0 | 0 |

### 50 · Round robin metrics

[Round Robin Scheduling (Turnaround Time & Waiting Time)](https://www.youtube.com/watch?v=7TpxxTNrcTg) · 19:28 · Transcript · [2:16 Creating the Gantt Chart](https://www.youtube.com/watch?v=7TpxxTNrcTg&t=136s) · [8:58 Turnaround and Waiting Times](https://www.youtube.com/watch?v=7TpxxTNrcTg&t=538s) · [13:02 Waiting Time Formula Method](https://www.youtube.com/watch?v=7TpxxTNrcTg&t=782s) · [17:42 Average Time Calculations](https://www.youtube.com/watch?v=7TpxxTNrcTg&t=1062s)

Count waiting gaps between slices, including the interval before first service. Alternatively subtract total burst from turnaround when there is no blocking. Both methods should agree.

<details>
<summary>Example and reasoning</summary>

For the preceding trace A waits 2–4 and 6–7 for 3 units. B waits 0–2 and 4–6 for 4 units. Mean waiting is 3.5. Completions 8 and 7 give mean turnaround 7.5.

</details>

### 51 · Arrivals during a quantum

[Round Robin Scheduling - Solved Problem (Part 1)](https://www.youtube.com/watch?v=QlCmgBOMjlI) · 19:54 · Transcript · [1:37 Gantt chart construction](https://www.youtube.com/watch?v=QlCmgBOMjlI&t=97s) · [19:00 Conclusion](https://www.youtube.com/watch?v=QlCmgBOMjlI&t=1140s)

The lecture uses five jobs and a quantum of two. Maintain an explicit ready queue after every slice. Append arrivals in chronological order. State which event wins if a new job arrives exactly at expiry.

<details>
<summary>Example and reasoning</summary>

Practice with A needing 4 at time zero, B needing 1 at time one and C needing 2 at time two. If arrivals enter before requeue, the queue at time two is B, C, A. Predict the finish order before continuing.

</details>

### 52 · Read the last slice

[Round Robin Scheduling - Solved Problem (Part 2)](https://www.youtube.com/watch?v=wioTortHb_g) · 6:51 · Transcript · [1:24 Calculating turnaround time](https://www.youtube.com/watch?v=wioTortHb_g&t=84s) · [2:28 Determining completion times](https://www.youtube.com/watch?v=wioTortHb_g&t=148s) · [4:22 Calculating waiting time](https://www.youtube.com/watch?v=wioTortHb_g&t=262s) · [5:27 Final average calculations](https://www.youtube.com/watch?v=wioTortHb_g&t=327s)

For the practice queue B finishes at 3, C at 5 and A at 7. Their turnarounds are 2, 3 and 7. Subtracting respective bursts gives waits of 1, 1 and 3.

<details>
<summary>Example and reasoning</summary>

For the lecture’s separate five-job example, waits of 8, 8, 2, 4 and 7 sum to 29. Average wait is 5.8. Average turnaround is 8.6, implying 14 units of total CPU service across five jobs.

</details>

### 53 · Multilevel queues

[Multilevel Queue Scheduling Algorithm](https://www.youtube.com/watch?v=fvkSXMZaBNY) · 14:36 · Transcript · [3:01 Algorithm structure](https://www.youtube.com/watch?v=fvkSXMZaBNY&t=181s) · [5:06 Queue scheduling example](https://www.youtube.com/watch?v=fvkSXMZaBNY&t=306s) · [7:13 Scheduling between queues](https://www.youtube.com/watch?v=fvkSXMZaBNY&t=433s) · [9:57 Five-queue example](https://www.youtube.com/watch?v=fvkSXMZaBNY&t=597s)

Classify tasks into distinct queues. Each queue can have its own discipline. A second policy decides which queue gets CPU time. Strict priority can starve lower queues. Time allocation gives them a defined share under contention.

<details>
<summary>Example and reasoning</summary>

Interactive work might use round robin while batch work uses FCFS. With an 80/20 split and both queues backlogged, about 20 of 100 service units go to batch work, ignoring overhead.

</details>

### 54 · Feedback queues

[Multilevel Feedback-Queue Scheduling Algorithm](https://www.youtube.com/watch?v=1KLuC0knvs8) · 14:13 · Transcript · [1:13 MLFQ core concepts](https://www.youtube.com/watch?v=1KLuC0knvs8&t=73s) · [5:14 Example of MLFQ](https://www.youtube.com/watch?v=1KLuC0knvs8&t=314s) · [10:05 MLFQ parameters](https://www.youtube.com/watch?v=1KLuC0knvs8&t=605s)

MLFQ lets jobs change queues using observed behavior. A task consuming its allotment can move down. A periodic boost gives waiting work another chance. Specify initial placement, allotments, demotion and promotion rules.

<details>
<summary>Example and reasoning</summary>

Give a new job 2 units at the top, then 4 below. A CPU-heavy job needing 9 consumes both allotments and has 3 left for the next queue. Track cumulative usage to avoid rewarding repeated early yields.

</details>

### 55 · Comparing algorithms

[Scheduling Algorithms – Solved Problems](https://www.youtube.com/watch?v=g6QjVDyGgSE) · 21:59 · Transcript · [0:31 Maximizing throughput](https://www.youtube.com/watch?v=g6QjVDyGgSE&t=31s) · [4:32 Non-preemptive scheduling](https://www.youtube.com/watch?v=g6QjVDyGgSE&t=272s) · [7:23 Algorithm characteristics](https://www.youtube.com/watch?v=g6QjVDyGgSE&t=443s) · [11:19 FCFS vs RR completion order](https://www.youtube.com/watch?v=g6QjVDyGgSE&t=679s) · [17:43 Priority based scheduling](https://www.youtube.com/watch?v=g6QjVDyGgSE&t=1063s)

Compare algorithms on identical arrivals, burst lengths, tie rules and switch costs. Finishing more jobs early, minimizing average wait and giving everyone early service are different objectives.

<details>
<summary>Example and reasoning</summary>

A needs 6 and B needs 1 at zero. FCFS with A first finishes A then B. Round robin with quantum 2 finishes B at 3 before A. Both need 7 useful CPU units. Completion order can change even when total work stays fixed.

</details>

#### Lab 7

```bash
awk 'BEGIN {print 17/23*100, (38+0+37+28+42)/5, (8+8+2+4+7)/5}'
```

Match the outputs to lectures 42, 47 and 52. The first is a percentage and the others are mean waiting times.

[Back to contents](#contents)

## Synchronization


```mermaid
flowchart TD
    n0["Producer"] --> n1["Reserve empty slot"] --> n2["Lock and insert"] --> n3["Unlock and signal full"]
    n3 --> n4["Consumer"] --> n5["Reserve full slot"] --> n6["Lock and remove"] --> n7["Unlock and signal empty"]
    n7 --> n0
```


### 56 · How an update gets lost

[Process Synchronization](https://www.youtube.com/watch?v=ph2awKa8r5Y) · 21:26 · Transcript · [0:31 Cooperating processes](https://www.youtube.com/watch?v=ph2awKa8r5Y&t=31s) · [1:37 The synchronization problem](https://www.youtube.com/watch?v=ph2awKa8r5Y&t=97s) · [3:37 Producer consumer problem](https://www.youtube.com/watch?v=ph2awKa8r5Y&t=217s) · [6:09 Shared data inconsistency](https://www.youtube.com/watch?v=ph2awKa8r5Y&t=369s) · [10:51 Machine level execution](https://www.youtube.com/watch?v=ph2awKa8r5Y&t=651s) · [13:14 Race conditions explained](https://www.youtube.com/watch?v=ph2awKa8r5Y&t=794s) · [18:48 Summary and next steps](https://www.youtube.com/watch?v=ph2awKa8r5Y&t=1128s)

A source-level increment can involve a load, arithmetic and store. Two workers can read the same old value before either writes. The outcome then depends on timing, even on a single core that switches between instructions.

<details>
<summary>Example and reasoning</summary>

A producer and consumer both read count 5. One computes 6 and the other 4. If the consumer writes last the final value is 4, though one insertion and one removal should leave 5. Protect the entire update.

</details>


```mermaid
flowchart TD
    n0["Count is 5"] --> n1["Producer reads 5"] --> n2["Computes 6"] --> n3["Writes 6"]
    n0 --> n4["Consumer reads 5"] --> n5["Computes 4"] --> n6["Writes 4"]
    n3 --> n6 --> n7["Count is 4"]
```


### 57 · Three critical-section requirements

[The Critical-Section Problem](https://www.youtube.com/watch?v=UtEORPakw5Y) · 13:50 · Instructor outline

Entry code requests access, the critical section touches shared state, exit releases access and remainder code does independent work. Mutual exclusion limits simultaneous entrants. Progress prevents indefinite postponement of selection by outsiders. Bounded waiting limits overtaking.

<details>
<summary>Example and reasoning</summary>

Strictly alternating A and B keeps them apart, but A can wait forever when B no longer wants a turn. Test the single-interested-worker case as well as the simultaneous case.

</details>

### 58 · Peterson’s two-process solution

[Peterson’s Solution](https://www.youtube.com/watch?v=gYCiTtgGR5Q) · 21:31 · Transcript · [0:31 Understanding the problem](https://www.youtube.com/watch?v=gYCiTtgGR5Q&t=31s) · [2:15 Data structures and variables](https://www.youtube.com/watch?v=gYCiTtgGR5Q&t=135s) · [5:01 Peterson's algorithm logic](https://www.youtube.com/watch?v=gYCiTtgGR5Q&t=301s) · [7:04 Process Pi structure](https://www.youtube.com/watch?v=gYCiTtgGR5Q&t=424s) · [11:33 Process Pj structure](https://www.youtube.com/watch?v=gYCiTtgGR5Q&t=693s) · [12:35 Execution example](https://www.youtube.com/watch?v=gYCiTtgGR5Q&t=755s) · [17:36 Verification and summary](https://www.youtube.com/watch?v=gYCiTtgGR5Q&t=1056s)

Each participant raises its interest flag and gives the other the tie-breaking turn. It waits while the other is interested and has the turn. On exit it clears its own flag. The textbook proof assumes atomic reads and writes with sequential consistency.

<details>
<summary>Example and reasoning</summary>

If both flags are true and the last assignment gives B the turn, A waits and B enters. Once B clears its flag A can continue. Ordinary unsynchronized variables in modern C do not supply these guarantees.

</details>

### 59 · Test and set

[Test and Set Lock](https://www.youtube.com/watch?v=5oZYS5dTrmk) · 19:01 · Instructor outline

One atomic operation returns the old lock value and sets it to busy. A caller that saw free enters. Other callers repeat the test until release. An atomic exchange prevents two callers from seeing the same free state.

<details>
<summary>Example and reasoning</summary>

A sees 0 and leaves 1. B sees 1 and spins. When A releases to 0, B may succeed. There is no guaranteed arrival order. Real locks also need memory ordering, and long waits can waste CPU.

</details>

### 60 · Semaphore permits

[Semaphores](https://www.youtube.com/watch?v=XDIOC2EY5JE) · 22:51 · Transcript · [0:37 What is a semaphore](https://www.youtube.com/watch?v=XDIOC2EY5JE&t=37s) · [2:03 Atomic operations P and V](https://www.youtube.com/watch?v=XDIOC2EY5JE&t=123s) · [3:58 Defining wait and signal](https://www.youtube.com/watch?v=XDIOC2EY5JE&t=238s) · [10:16 Binary semaphores](https://www.youtube.com/watch?v=XDIOC2EY5JE&t=616s) · [16:31 Counting semaphores](https://www.youtube.com/watch?v=XDIOC2EY5JE&t=991s)

A counting semaphore represents permits. Wait, also called P, acquires one or blocks when none is available. Signal, also called V, releases one or wakes a waiter. A binary semaphore models at most one available permit and need not track ownership like a mutex.

<details>
<summary>Example and reasoning</summary>

Start with three database slots. Three successful waits exhaust them. A fourth request blocks until another returns a slot. Always return a permit on error paths or capacity gradually disappears.

</details>

### 61 · What semaphores cannot guarantee

[Disadvantages of Semaphores](https://www.youtube.com/watch?v=2cGo2HdA0dM) · 11:05 · Transcript · [2:41 Overcoming busy waiting](https://www.youtube.com/watch?v=2cGo2HdA0dM&t=161s) · [5:55 Deadlocks and starvation](https://www.youtube.com/watch?v=2cGo2HdA0dM&t=355s)

Spinning consumes CPU while waiting. A blocking implementation can park a task and wake it later but needs an atomic transition into the wait queue. Incorrect acquisition order can deadlock. Unfair wakeups can starve a waiter.

<details>
<summary>Example and reasoning</summary>

A holds X and waits for Y while B holds Y and waits for X. Both can sleep indefinitely with almost zero CPU load. A consistent order for acquiring X and Y breaks this cycle.

</details>

### 62 · Bounded buffer protocol

[The Bounded Buffer Problem](https://www.youtube.com/watch?v=Qx3P2wazwI0) · 15:48 · Instructor outline

For N slots initialize empty to N, full to zero and mutex to one. A producer waits on empty, takes mutex, inserts, releases mutex and signals full. A consumer waits on full, takes mutex, removes, releases mutex and signals empty.

<details>
<summary>Example and reasoning</summary>

If a producer takes mutex before waiting on a full buffer, the consumer cannot acquire mutex to free a slot. Wait for capacity first. At rest empty plus full equals N. In-flight reservations can temporarily change that sum.

</details>

### 63 · Readers and writers

[The Readers Writers Problem](https://www.youtube.com/watch?v=p2XDhW5INOo) · 15:32 · Transcript · [4:30 Semaphore solution overview](https://www.youtube.com/watch?v=p2XDhW5INOo&t=270s) · [7:06 Writer process algorithm](https://www.youtube.com/watch?v=p2XDhW5INOo&t=426s) · [8:40 Reader process algorithm](https://www.youtube.com/watch?v=p2XDhW5INOo&t=520s)

Multiple readers can coexist while a writer needs exclusive access. In a reader-preference solution a mutex protects the reader count. The first reader acquires the resource and the last releases it. Writers acquire the resource directly.

<details>
<summary>Example and reasoning</summary>

If a second reader arrives before the first leaves, the writer still waits. A continuous stream can delay it indefinitely. A fair queue or gate for waiting writers changes the admission policy.

</details>

### 64 · Dining philosophers

[The Dining Philosophers Problem](https://www.youtube.com/watch?v=FYUi-u7UWgw) · 20:16 · Transcript · [4:46 Resource allocation context](https://www.youtube.com/watch?v=FYUi-u7UWgw&t=286s) · [5:52 Semaphore solution](https://www.youtube.com/watch?v=FYUi-u7UWgw&t=352s) · [9:24 Algorithm structure](https://www.youtube.com/watch?v=FYUi-u7UWgw&t=564s) · [13:00 The deadlock risk](https://www.youtube.com/watch?v=FYUi-u7UWgw&t=780s) · [16:36 Deadlock remedies](https://www.youtube.com/watch?v=FYUi-u7UWgw&t=996s)

Each of five neighbors needs two shared utensils. If everyone holds one and waits for the next, no one can finish. Distinguish this circular wait from starvation, where others keep eating but one participant rarely succeeds.

<details>
<summary>Example and reasoning</summary>

Require every participant to take the lower-numbered utensil first. A circular chain of strictly increasing numbers cannot return to its start. Another approach limits the number competing at once to four.

</details>

### 65 · Monitors and condition variables

[Monitors](https://www.youtube.com/watch?v=ufdQ0GR855M) · 13:46 · Transcript · [0:54 Monitor high-level abstraction](https://www.youtube.com/watch?v=ufdQ0GR855M&t=54s) · [3:05 Structure of a monitor](https://www.youtube.com/watch?v=ufdQ0GR855M&t=185s) · [3:58 Syntax and shared variables](https://www.youtube.com/watch?v=ufdQ0GR855M&t=238s) · [5:44 Procedure features](https://www.youtube.com/watch?v=ufdQ0GR855M&t=344s) · [7:38 Condition constructs](https://www.youtube.com/watch?v=ufdQ0GR855M&t=458s) · [10:15 Schematic view and summary](https://www.youtube.com/watch?v=ufdQ0GR855M&t=615s)

A monitor groups protected state and operations with mutual exclusion. A condition wait releases the monitor lock while sleeping, then reacquires it before returning. A signal wakes an eligible waiter. It does not store a permit like a semaphore.

<details>
<summary>Example and reasoning</summary>

With Mesa-style conditions, use a while loop around the empty test. Another consumer could take the item before the awakened thread reacquires the lock. Recheck the predicate before removing anything.

</details>

### 66 · Granting both resources together

[Dining Philosophers Solution using Monitors](https://www.youtube.com/watch?v=K52NiClfvyE) · 15:04 · Transcript · [1:50 Data structures and logic](https://www.youtube.com/watch?v=K52NiClfvyE&t=110s) · [5:35 Pickup function](https://www.youtube.com/watch?v=K52NiClfvyE&t=335s) · [11:13 Putdown function](https://www.youtube.com/watch?v=K52NiClfvyE&t=673s) · [13:01 Deadlock prevention](https://www.youtube.com/watch?v=K52NiClfvyE&t=781s)

Represent each philosopher as thinking, hungry or eating. Inside the monitor, pickup marks a requester hungry. A test grants eating only when neither neighbor is eating. Putdown marks thinking and retests both neighbors.

<details>
<summary>Example and reasoning</summary>

If 0 eats, 1 and 4 wait, but 2 can eat when 3 is idle. No participant holds just one utensil while waiting. Deadlock avoidance alone does not establish a bound on how long a hungry participant waits.

</details>

#### Lab 8

```bash
python3 -c 'from queue import Queue; q=Queue(2); q.put(10); q.put(20); print(q.full(), q.get(), q.qsize())'
```

Expect True, 10 and 1. This single-thread demonstration checks capacity and FIFO order. Concurrent workers cannot rely on a prior full check remaining true.

[Back to contents](#contents)

## Exam practice


```mermaid
flowchart TD
    n0["A raises flag"] --> n1["B raises flag"] --> n2["A checks B"] --> n3["B checks A"]
    n3 --> n4["Both wait"]
    n4 --> n5["Flags remain set"] --> n4
```


### 67 · Mutual exclusion without progress

[Process Synchronization - Problem 1](https://www.youtube.com/watch?v=WIj06NCxkWE) · 9:57 · Transcript · [1:05 Analyzing P1 and P2 methods](https://www.youtube.com/watch?v=WIj06NCxkWE&t=65s) · [2:38 Reviewing requirements](https://www.youtube.com/watch?v=WIj06NCxkWE&t=158s) · [3:55 Checking mutual exclusion](https://www.youtube.com/watch?v=WIj06NCxkWE&t=235s) · [6:02 Checking for progress](https://www.youtube.com/watch?v=WIj06NCxkWE&t=362s) · [8:49 Conclusion and final answer](https://www.youtube.com/watch?v=WIj06NCxkWE&t=529s)

In the two-Boolean exercise, one process spins while the values match and the other while they differ. The conditions are complementary, so both cannot pass together under the given protocol.

<details>
<summary>Example and reasoning</summary>

Choose equal values and let only the process that needs inequality request entry. The other stays in its remainder section. Nobody changes the values, so the first waits despite an empty section. Exclusion holds and progress fails.

</details>

### 68 · Two or three prints?

[Process Synchronization - Problem 2](https://www.youtube.com/watch?v=_yl0qAnsa_8) · 13:28 · Transcript · [2:32 Analyzing the question](https://www.youtube.com/watch?v=_yl0qAnsa_8&t=152s) · [3:58 Scenario one analysis](https://www.youtube.com/watch?v=_yl0qAnsa_8&t=238s) · [8:48 Scenario two analysis](https://www.youtube.com/watch?v=_yl0qAnsa_8&t=528s) · [12:28 Final answer determination](https://www.youtube.com/watch?v=_yl0qAnsa_8&t=748s)

Initially only S0 has a permit. P0 prints once and enables two helpers. Each can signal S0 once. Since S0 is binary, two signals before the next wait may collapse to one available permit.

<details>
<summary>Example and reasoning</summary>

If both helpers finish before P0 consumes a permit, P0 prints twice in total. If P0 consumes between signals, it prints three times. Assuming the enabled processes run, the guaranteed answer is at least twice.

</details>

### 69 · Two flags and no tie-breaker

[Process Synchronization - Problem 3](https://www.youtube.com/watch?v=A41_0uRnb2A) · 8:18 · Transcript · [0:23 Analyzing the construct](https://www.youtube.com/watch?v=A41_0uRnb2A&t=23s) · [2:55 Evaluating options](https://www.youtube.com/watch?v=A41_0uRnb2A&t=175s) · [4:41 Deadlock scenario and solution](https://www.youtube.com/watch?v=A41_0uRnb2A&t=281s)

Each process announces interest before waiting for the other flag to clear. Both can raise their flags before either checks. Neither reaches its exit code, which is the only place the flag is cleared.

<details>
<summary>Example and reasoning</summary>

Trace A raises, B raises, A reads true, B reads true. Mutual exclusion survives because nobody enters. Deadlock is possible. Compare lesson 58 to identify the missing tie-break.

</details>

### 70 · Finding the extreme values

[Process Synchronization - Problem 4](https://www.youtube.com/watch?v=fWL8HAIrgMw) · 9:19 · Transcript · [1:11 Analyzing system behavior](https://www.youtube.com/watch?v=fWL8HAIrgMw&t=71s) · [3:47 Calculating minimum value](https://www.youtube.com/watch?v=fWL8HAIrgMw&t=227s) · [6:16 Calculating maximum value](https://www.youtube.com/watch?v=fWL8HAIrgMw&t=376s) · [8:39 Final solution calculation](https://www.youtube.com/watch?v=fWL8HAIrgMw&t=519s)

Start D at 100. The updates add 20, subtract 50 and add 10. Split each into a read and a later write. With serialized updates the final value is 80, but interleaving allows stale writes.

<details>
<summary>Example and reasoning</summary>

For the minimum, the subtractor reads 100 and writes 50 after both additions finish. For the maximum, the first adder reads 100, the subtractor finishes, then the adder writes 120 and the last adds 10. The range is 130 − 50 = 80.

</details>

### 71 · Counting semaphore arithmetic

[Process Synchronization - Problem 5](https://www.youtube.com/watch?v=LlnBI2yjvlg) · 4:03 · Transcript · [0:53 Semaphore concepts](https://www.youtube.com/watch?v=LlnBI2yjvlg&t=53s) · [1:32 Wait and signal definitions](https://www.youtube.com/watch?v=LlnBI2yjvlg&t=92s) · [2:20 Calculating P operations](https://www.youtube.com/watch?v=LlnBI2yjvlg&t=140s) · [3:16 Final calculation and answer](https://www.youtube.com/watch?v=LlnBI2yjvlg&t=196s)

Start at 10 permits. Six completed P operations reduce the count to 4. Four V operations restore it to 8. For this trace every wait can finish without blocking.

<details>
<summary>Example and reasoning</summary>

Change the initial count to 2. A single thread doing six waits before any signals blocks at the third wait. A calculation that subtracts every requested wait would silently assume execution that cannot happen.

</details>

#### Lab 9

```bash
python3 -c 'from itertools import permutations; print({100+sum(p) for p in permutations([20,-50,10])})'
```

Every serial order returns 80. Compare this to the stale writes in lesson 70. The range and the serialized result happen to be equal.

[Back to contents](#contents)

## Chapter previews


```mermaid
flowchart TD
    n0["Virtual address"] --> n1["Page number"] --> n2["Page table"]
    n0 --> n3["Offset"]
    n2 --> n4["Resident frame"] --> n5["Physical address"]
    n3 --> n5
    n2 --> n6["Missing valid page"] --> n7["Fault handler"] --> n8["Populate page"] --> n9["Retry"]
```


### 72 · Deadlock

[Deadlocks](https://www.youtube.com/watch?v=7bnpFpYZtVk) · 1:01 · Preview · supplementary notes

Four necessary conditions for resource deadlock are mutual exclusion, holding resources while waiting, no forced preemption of the held resource and circular wait. Prevention rules out a condition. Avoidance considers whether a safe completion sequence remains.

<details>
<summary>Example and reasoning</summary>

If every lock has one instance, a cycle in the wait-for graph establishes deadlock in the usual model. With multiple resource instances a cycle alone may be inconclusive. Check whether another holder can finish and release one.

</details>


```mermaid
flowchart TD
    n0["Task A"] --> n1["Needs Y"] --> n2["Task B"] --> n3["Needs X"] --> n0
```


In this cycle B owns Y and A owns X. Neither can make the release that the other needs.

### 73 · Main memory

[Main Memory](https://www.youtube.com/watch?v=d9WyerblWQc) · 1:10 · Preview · supplementary notes

A process uses virtual addresses. Hardware translates them into physical addresses using mappings maintained by the OS. Fixed-size pages can occupy nonadjacent physical frames. A translation cache called the TLB avoids repeating many table walks.

<details>
<summary>Example and reasoning</summary>

With 4096-byte pages, address 9000 has page number 2 and offset 808. If page 2 maps to frame 7, the physical address is 7 × 4096 + 808 = 29480. The offset stays unchanged.

</details>

### 74 · Virtual memory

[Virtual Memory](https://www.youtube.com/watch?v=puobwv1xjqc) · 1:19 · Preview · supplementary notes

Demand paging lets a valid page be populated on first access. A minor fault may need no storage read. A major fault requires I/O. An invalid access can instead end in a process signal. Heavy eviction and refaulting can cause thrashing.

<details>
<summary>Example and reasoning</summary>

With three empty frames and FIFO, requests A B C A D load A, B and C, hit A, then evict A. LRU instead evicts B because A was just used. A TLB miss alone need not fault.

</details>

### 75 · Files and directories

[File Systems](https://www.youtube.com/watch?v=pQ2coSLQvX4) · 0:51 · Preview · supplementary notes

A directory relates a name to a file object. An open descriptor is a process-local handle. Two hard links can name the same inode. A symbolic link stores a target path and can become dangling.

<details>
<summary>Example and reasoning</summary>

A process keeps an old log open after rotation removes the last name. Disk space may remain occupied until the final reference closes. This can explain a gap between filesystem usage and a directory walk.

</details>

### 76 · How files reach blocks

[File System Implementation](https://www.youtube.com/watch?v=-yNgx1pAa64) · 0:41 · Preview · supplementary notes

Contiguous allocation makes sequential access simple but growth harder. Linked allocation follows pointers and makes random access costly. Indexed allocation uses a structure to find blocks. Extents describe consecutive ranges compactly.

<details>
<summary>Example and reasoning</summary>

A 10 KiB file needs three 4 KiB data blocks in a simple non-sparse model. The last has 2 KiB unused. This excludes metadata. Journaling helps recover consistency after a crash but does not replace a backup.

</details>

### 77 · Mass storage

[Mass Storage Structure](https://www.youtube.com/watch?v=syq56cLrWdI) · 1:19 · Preview · supplementary notes

For a rotating disk, request time includes seek, rotational delay and transfer. Scheduling can reduce movement but overly favor nearby requests. SSDs avoid mechanical seeks and have different constraints, including flash erase behavior.

<details>
<summary>Example and reasoning</summary>

At 7200 revolutions per minute, a disk turns 120 times per second. A revolution takes about 8.33 ms. A random starting angle implies 4.17 ms average rotational delay before adding seek and transfer.

</details>

#### Lab 10

```bash
getconf PAGESIZE
grep -E "MemAvailable|SwapFree" /proc/meminfo
df -h .
df -i .
```

Compare your actual page size to the 4096-byte example. The two df calls distinguish filesystem capacity from inode availability.

[Back to contents](#contents)
