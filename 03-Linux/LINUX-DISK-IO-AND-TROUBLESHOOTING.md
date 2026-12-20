# Linux disk I/O troubleshooting

**Incident** • A monitoring dashboard takes nine seconds to open during the nightly backup. CPU usage stays low and the filesystem is only 60% full. Is the storage too slow? Which job is involved?

### Follow a read or write through Linux

```mermaid
flowchart TD
 A["Application reads a file"] --> B["Page cache"]
 B -->|Hit| C["Return cached data"]
 B -->|Miss| D["Filesystem and block layer"]
 E["Buffered writes"] --> F["Dirty pages"]
 F -->|Writeback| D
 D --> G["Local or virtual disk"]
```

**Why timing matters** • A cached read can complete without disk access. A buffered write can return before Linux sends data to storage. Later, a kernel worker may write the dirty pages. Compare process and device measurements over the same period and account for this delay.

### How to read an extended iostat report

| Column | Meaning | Question to ask |
|---|---|---|
| r/s, w/s | Completed reads and writes per second | Is the workload doing many small operations? |
| rkB/s, wkB/s | Read and write throughput | Is a large transfer using the available bandwidth? Check the displayed units. |
| r_await, w_await | Average read and write time in milliseconds, including queueing | Which direction is slower than usual? Averages can hide slow individual requests. |
| aqu-sz | Average number of outstanding requests | Is the backlog growing as response time rises? Older releases may show avgqu-sz. |
| %util | Portion of elapsed time with I/O in progress | Can this device serve requests in parallel? A busy SSD or RAID array may have spare capacity. |

**Practice calculation** • A device completes 200 reads and 100 writes each second. That is 300 read/write IOPS. At an average of 16 KiB per operation, throughput is 4,800 KiB/s, about 4.69 MiB/s. A small transfer rate can still represent many requests.

**20-minute plan** • Learn the columns for five minutes. Run the read-only checks for ten minutes. Explain the incident on page three in your own words for five minutes.

## Read-only lab for a Linux host

### 1. Map the affected path to storage

```bash
date -Is
path=/var/log
findmnt -T "$path" -o TARGET,SOURCE,FSTYPE
df -hT "$path"
df -i "$path"
lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINT
```

Replace /var/log with an existing application data path. Check free space and inodes separately. For LVM, trace the logical volume to its backing devices. Do not add their I/O totals together. For NFS, also investigate the network and remote server. A container may hide host devices.

### 2. Sample activity during the slowdown

```bash
vmstat 1 6
ps -eo pid,stat,wchan:28,comm | awk 'NR == 1 || $2 ~ /^D/'
if [ -r /proc/pressure/io ]; then cat /proc/pressure/io; fi
```

Look at b for blocked tasks, wa for CPU time accounted as I/O wait and si/so for swap activity. Persistent D means uninterruptible sleep. The wait location can help identify the subsystem. The optional pressure file shows time tasks lose to I/O stalls.

### 3. Compare devices and processes

```bash
iostat -xz -y 1 5
pidstat -d 1 5
sudo iotop -o -b -n 5 -d 1
```

Run these in separate terminals for matching intervals. The first two come from sysstat. The -y flag skips the since-boot report and -z hides idle devices. In pidstat, compare kB_rd/s and kB_wr/s. Use iotop to find active tasks when installed and permitted. Kernel accounting settings can limit what it shows.

### 4. Check a PID without extra packages

```bash
pid=$$
for sample in 1 2; do
    date -Is
    grep -E '^(read_bytes|write_bytes):' "/proc/$pid/io"
    if [ "$sample" = 1 ]; then sleep 5; fi
done
```

Start with your shell, then substitute an authorized PID. Subtract the first counter from the second and divide by elapsed seconds. A 10 MiB rise over five seconds is about 2 MiB/s. Verify the PID still belongs to the same process. These counters do not identify a specific disk.

## Case study • A slow dashboard

**Sample incident** • A Nagios dashboard and a backup job use the same logical volume. Compare the same device before, during and after the backup. The values below are illustrative.

| Observation | Normal | During backup | After backup |
|---|---|---|---|
| Dashboard response | 0.4 s | 9.0 s | 0.5 s |
| Read latency | 2 ms | 48 ms | 3 ms |
| Write latency | 3 ms | 36 ms | 4 ms |
| Average queue | 0.6 | 14.4 | 0.8 |
| Blocked tasks | 0 | 7 | 0 |

### Test the hypothesis

**1. Establish timing.** Use timestamps from your monitoring system and the backup log. Check whether the delay starts and ends with the backup. Compare another night with similar dashboard traffic.

**2. Identify the workload.** Suppose pidstat shows the backup reading heavily while monitoring workers are blocked. Confirm that the backup source and application data use the affected device. A high transfer rate on a different device is weaker evidence.

**3. Rule out other causes.** Look for swapping, storage errors and retries. On a systemd host with journal access, use the following read-only checks during the incident.

```bash
free -h
sudo journalctl -k --since "30 minutes ago" --no-pager |
    grep -Ei 'I/O error|timed out|reset|nvme|blk_update_request'
```

A match may be routine. Review the full event, timestamp and device name. No match does not rule out a storage problem. In a VM, compare guest data with the host datastore and any IOPS or bandwidth limits.

### Explain the decision

“Storage contention during backup is my leading explanation. Device latency, queue depth and user response time rise together. I would test an approved schedule change or rate limit, then compare the next run under similar load.”

**Production caution** • Avoid write benchmarks, cache drops, killing jobs or restarting services based on a single high reading. If errors suggest a failing device, preserve logs and follow the storage incident procedure.

## Interview practice • Fundamentals

1. **What is disk I/O?** It is the movement of data to and from storage through read and write operations.
2. **How do IOPS and throughput differ?** IOPS counts operations per second. Throughput measures the amount of data transferred per second.
3. **What is disk latency?** The elapsed time to complete an I/O request. Measurements at the application and block device can differ.
4. **What does await include?** Both time waiting in the queue and time being serviced at the measured device.
5. **What does aqu-sz mean?** It is the average number of outstanding I/O requests during the interval.
6. **Can a disk with free space be slow?** Yes. Capacity, latency and throughput measure different properties.
7. **Does 100% utilization always mean saturation?** No. A parallel device can remain busy throughout an interval and still handle additional requests.
8. **What does D state mean?** A task is in uninterruptible sleep. It can be waiting for local storage, a network filesystem or another kernel operation.
9. **Why might high load occur with idle CPU?** Linux counts tasks in uninterruptible sleep toward load even while those tasks use little CPU.
10. **Why might a second file read be faster?** Linux may serve the data from page cache and avoid another physical read.

### Quick calculation

A workload completes 500 requests per second with an average request size of 8 KiB. What is its throughput?

**Answer** • 500 × 8 KiB = 4,000 KiB/s, about 3.91 MiB/s. To judge whether this is a problem, check request latency and application response time.

## Interview practice • Diagnosis

11. **How do you find the disk behind a directory?** Use findmnt -T on the path, then trace the source through lsblk. Check the filesystem type first.
12. **How do you avoid an old average in iostat?** Use -y with an interval to omit the first report covering activity since boot.
13. **How do you find a heavy writer?** Compare pidstat -d write rates and active tasks in iotop during the same interval.
14. **Why can iotop and iostat disagree?** They count at different layers. Cache, delayed writeback, merged requests and sample timing affect the totals.
15. **Can high I/O wait prove hardware failure?** No. Check device errors, latency, workload changes and host storage health.
16. **What if sysstat is unavailable?** Use vmstat, process states and two samples of /proc/PID/io. These cannot provide all device latency metrics.
17. **How can memory pressure cause disk activity?** Swapping and repeated reads of reclaimed file pages can increase storage work.
18. **Why is a database slow despite low throughput?** Small synchronous operations can spend most of their time waiting for durable writes.
19. **What if the affected path is on NFS?** Examine client mount statistics, network delays and server storage. Local disk counters alone miss the remote path.
20. **How do you validate a fix?** Compare response time, queue depth, latency and errors with the baseline under similar load. Verify that the backup still completes on time.

### Reference manuals

- [iostat device metrics](https://man7.org/linux/man-pages/man1/iostat.1.html)
- [pidstat process activity](https://man7.org/linux/man-pages/man1/pidstat.1.html)
- [iotop options and permissions](https://man7.org/linux/man-pages/man8/iotop.8.html)
- [Linux process I/O accounting](https://man7.org/linux/man-pages/man5/proc_pid_io.5.html)
