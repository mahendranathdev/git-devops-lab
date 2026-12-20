# Topic 4 | Linux filesystems and inodes

**Linux for DevOps · Rocky Linux · 25 minutes for both labs · 55 minutes for the complete lesson**

[Boot process](LINUX-BOOT-PROCESS.md) · [Process management](LINUX-PROCESS-MANAGEMENT.md) · [Memory management](LINUX-MEMORY-MANAGEMENT.md)

A monitoring server has 20 GB free, but the application cannot create its next log file. What would you check before asking for a bigger disk?

**Start with the directory where the write failed.** Find its mount, then check both available space and available inodes. The first lab shows how Linux connects a filename to its data. The second shows why a running process can keep using a deleted log.

[Directory guide](#directory-guide) · [Inodes](#inodes) · [Lab A](#lab-a) · [Lab B](#lab-b) · [Troubleshooting](#troubleshooting) · [Interview practice](#interview-practice)

## Filesystems and mount points

A **filesystem** organizes, stores and retrieves files and directories. A **mount point** is the place in the Linux directory tree where a filesystem becomes accessible.

Suppose your application writes to `/var/log/monitor/app.log`. Linux starts at the root directory `/` and looks up each part of the path. The server may have a separate filesystem mounted at `/var` or `/var/log`. Checking only `/` can miss a full log filesystem.

| Filesystem | Where you might see it |
| --- | --- |
| XFS | Data and system volumes on Rocky Linux and RHEL servers |
| ext4 | General-purpose Linux volumes |
| Btrfs | Systems that use features such as snapshots and subvolumes |
| NFS | Shared files on a remote server |
| tmpfs | Temporary files backed by memory and potentially swap |
| OverlayFS | Layered filesystems, often used for containers |

### Inspect a server without changing it

```bash
lsblk -f
df -Th
findmnt
```

| Command | What to look for |
| --- | --- |
| `lsblk` | Disks, partitions and logical volumes. |
| `lsblk -f` | Filesystem types, labels, UUIDs and mount points on block devices. |
| `df -Th` | Filesystem types and space used on mounted filesystems. |
| `findmnt` | The mount tree, including mounts without a local disk. |

If a file does not exist yet, use its closest existing parent directory. The examples use `/var/log`.

```bash
findmnt -T /var/log -o TARGET,SOURCE,FSTYPE
df -h /var/log
df -i /var/log
du -sh /var/log
```

| Command | Read these fields | Question it answers |
| --- | --- | --- |
| `findmnt -T` | TARGET, SOURCE, FSTYPE | Which mount and filesystem serve the path? |
| `df -h` | Avail, Use% | How much capacity is available on that filesystem? |
| `df -i` | IFree, IUse% | How many inodes does the filesystem report as available? |
| `du -sh` | Total for the given path | How much space do accessible files under this directory use? |

If `TARGET` is `/`, the logs share the root filesystem. If it is `/var`, examine that mount. For a container, check the path in the same mount environment as the application.

## Directory guide

| Directory | Purpose | Example |
| --- | --- | --- |
| `/` | Root of the directory tree | Starting point for absolute paths |
| `/boot` | Boot files | Kernel and initramfs |
| `/etc` | System configuration | `/etc/ssh/sshd_config` |
| `/var` | Data that changes as services run | Logs, queues and databases |
| `/var/log` | System and application logs | `/var/log/secure` on systems configured to write it |
| `/home` | User home directories | `/home/alex` |
| `/root` | Home directory of the root user | `/root/.bashrc` |
| `/tmp` | Temporary files | A directory made by `mktemp -d` |
| `/dev` | Device files | `/dev/sda` |
| `/proc` | Kernel and process information | `/proc/meminfo`, `/proc/1/status` |
| `/sys` | Kernel and device information | `/sys/class/net` |
| `/opt` | Additional application software | `/opt/monitor` |
| `/mnt` | Temporary mount points | `/mnt/backup` |
| `/usr` | Programs, libraries and shared data | `/usr/bin` |
| `/run` | Runtime state | PID files and sockets |

## Inodes

A PID identifies a process in its PID namespace. An **inode number** identifies a filesystem object within its filesystem at a particular time. Numbers can be reused later. Different filesystems can also use the same number.

| Part | Example | Job |
| --- | --- | --- |
| Directory entry | `app.log` | Maps a filename to an inode number. |
| Inode | `10501` | Records metadata and helps locate the file's data. |
| Data | `service started` | The bytes you read with `cat`. Filesystems typically store file data in blocks. |

```mermaid
flowchart TD
    A["Directory entry for app.log"] --> B["Inode 10501"]
    B --> C["Owner, group and permissions"]
    B --> D["Size, timestamps and link count"]
    B --> E["Data block locations"]
    E --> F["File contents"]
```

The inode also records file type. A directory entry holds the filename. Linux resolves a full path by looking up the successive names. Multiple names can lead to the same inode.

### Read file metadata

```bash
ls -li /etc/hosts
stat /etc/hosts
stat -c 'device=%d inode=%i links=%h size=%s name=%n' /etc/hosts
```

Example output from `ls -li` will vary by machine.

```text
10501 -rw-r--r-- 1 root root 158 Dec 18 10:00 /etc/hosts
```

Here `10501` is the inode number. The `1` after the permissions is the hard link count. The owner and group are both `root`. The file is 158 bytes long.

### Timestamps in stat

| Field | Meaning | Example |
| --- | --- | --- |
| Access / atime | Last recorded data access | Reading may update it, depending on mount options. |
| Modify / mtime | Last change to file contents | Appending a log line changes it. |
| Change / ctime | Last change to inode status | Changing permissions or writing data updates it. |
| Birth | Creation time when supported | A dash means this information was unavailable to the tool. |

**Interview tip** Remember that `ctime` means status change time. Look for Birth if you need the creation time.

## Hard links, symbolic links and copies

```mermaid
flowchart TD
    S["current.log · symbolic link"] --> P["Inode 10502 stores the path app.log"]
    P -->|Path lookup| A["app.log"]
    A --> I["Inode 10501 · two hard links"]
    B["second.log"] --> I
    I --> D["File contents"]
```

| Question | Hard link | Symbolic link or soft link | Ordinary copy to a new name |
| --- | --- | --- | --- |
| Command | `ln app.log second.log` | `ln -s app.log current.log` | `cp app.log copy.log` |
| What is created? | Another name for the same inode | A separate link containing a path | A separate file with its own inode |
| Can it cross filesystems? | No | Yes | Yes |
| Can it refer to a directory? | Normally no | Yes | Use `cp -r` for a directory copy |
| Append to app.log | See the new line | See it through the target path | Copy stays unchanged |
| Remove app.log | The other name works | Link dangles until the path exists again | Copy still works |

A hard link is unsuitable as an independent backup. An in-place edit through either name changes the same bytes. A deployment can use a symlink such as `current` to point to a release directory.

## Lab A

**Predict which names still work after you remove the original filename.** Run the entire block in Bash as a regular user on a Linux lab machine. It creates a fresh temporary directory and removes only its own test files. The parentheses keep your current shell in its original directory.

```bash
(
  set -eu
  lab=$(mktemp -d)
  cd "$lab"

  # 1. Make a file, a second name, a symlink and a copy.
  printf 'started\n' > app.log
  ln app.log second.log
  ln -s app.log current.log
  cp app.log copy.log
  ls -li
  stat -c '%n inode=%i links=%h' app.log second.log current.log copy.log

  # 2. Append through the hard link. Compare the original and the copy.
  printf 'healthy\n' >> second.log
  cat app.log
  cat copy.log

  # 3. Remove one name. Inspect what survives.
  rm -- app.log
  stat -c '%n links=%h' second.log
  cat second.log
  readlink current.log
  if [ -L current.log ] && [ ! -e current.log ]; then
    echo 'current.log is now a dangling symlink'
  fi

  # 4. Remove the remaining lab names and empty directory.
  rm -- second.log current.log copy.log
  cd /
  rmdir -- "$lab"
)
```

### Compare your output

These are sample numbers. The relationship between them is what matters.

```text
app.log inode=10501 links=2
second.log inode=10501 links=2
current.log inode=10502 links=1
copy.log inode=10503 links=1
```

1. Initially `app.log` and `second.log` have the same inode and a link count of 2. The symlink and copy each have their own inode.
2. After the append, `cat app.log` prints both `started` and `healthy`. The copy prints only `started`.
3. After removing `app.log`, the link count for `second.log` drops to 1. Both lines remain readable. The symlink still contains the path `app.log`. Trying to read through it now would give `No such file or directory`.

**What if a program creates a new app.log?** The symbolic link will reach the new file. The hard link `second.log` will continue to reach the old one.

## Lab B

**Read a log after deleting its only name.** A file descriptor is a number a process uses to access an open file. Here Bash opens a test log on descriptor 3, removes its name and reads it through the descriptor.

```bash
(
  set -eu
  lab=$(mktemp -d)
  cd "$lab"
  printf 'still readable\n' > service.log
  exec 3< service.log
  rm -- service.log
  ls -A
  cat <&3
  exec 3<&-
  cd /
  rmdir -- "$lab"
)
```

`ls -A` shows an empty directory. Yet `cat <&3` prints `still readable`. In this exercise, `exec 3<&-` closes the last open reference. This is also why a server may keep using space after an administrator deletes a log.

```mermaid
flowchart TD
    A["Remove the filename"] --> B{"Any hard links left?"}
    B -->|Yes| C["Other names still work"]
    B -->|No| D{"Any open references?"}
    D -->|Yes| E["Process can still access the log"]
    E -->|Last reference released| F["Storage can be reclaimed"]
    D -->|No| F
```

## Troubleshooting

### Incident A | No space left on device with 20 GB free

A monitoring job creates a separate tiny file for every check. The next check fails when it tries to create a file. Here are example readings from one ext4 filesystem mounted at `/var`.

```text
$ df -h /var/log
Filesystem    Size   Used  Avail  Use%  Mounted on
/dev/sda2     100G    80G    20G   80%  /var

$ df -i /var/log
Filesystem    Inodes    IUsed  IFree  IUse%  Mounted on
/dev/sda2    1000000  1000000      0   100%  /var
```

**Diagnosis.** The filesystem has room for bytes but no free inodes for new files. A large number of tiny files can cause this. Inode allocation varies by filesystem, so check the actual mount and its readings.

```mermaid
flowchart TD
    A["Find the mount for the failing path"] --> B{"Any space available in df -h?"}
    B -->|No| C["Find large files and open deleted logs"]
    B -->|Yes| D{"Free inodes in df -i?"}
    D -->|No| E["Find directories with many small files"]
    D -->|Yes| F["Check the application mount and filesystem limits"]
```

Start with a small suspected directory on the affected mount. These examples assume the suspect is under `/var/log`.

```bash
du --inodes -x --max-depth=1 /var/log | sort -nr | head
du -xh --max-depth=1 /var/log | sort -hr | head
```

The first command ranks inode use. The second ranks allocated space. Both include the parent total. `-x` skips other filesystems. A permission error means the totals may be incomplete. Even a read-only scan can cause significant I/O because `--max-depth` limits the displayed depth while the scan still visits deeper files.

1. Identify the service or job creating the files.
2. Confirm the retention period with the owner before removing any data. Clean up only approved expired files.
3. Recheck both `df` readings and confirm the application can create its next file.
4. Fix the retention or rotation policy. Monitor both inode usage and available storage.

### Incident B | A 10 GB log was deleted but disk usage stayed high

```bash
df -h /var/log
sudo lsof -nP +L1
```

Use the second command if `lsof` is installed and you have permission. `+L1` lists open files with zero hard links. `-nP` skips hostname and port-name lookups. Look for a large regular file on the affected filesystem.

| Field | Example | How it helps |
| --- | --- | --- |
| COMMAND, PID | `monitor`, `2450` | Identify the service holding the file. |
| FD | `3w` | Descriptor 3 is open for writing. |
| DEVICE, NODE | `8,2`, `10501` | Match the filesystem and inode. |
| SIZE/OFF, NAME | Large size, name ending in `(deleted)` | Identify the old log and estimate its impact. |

A process can continue writing to the old file through an open descriptor. Use the service's documented log-reopen or rotation procedure. Coordinate a restart only if needed. Confirm the old handle disappeared, the active log receives new entries and space recovered. If `df` and `du` still disagree, check scan permissions, mount boundaries and filesystem overhead.

## Interview practice

Try each answer aloud before opening the explanation.

<details>
<summary><strong>1. What is an inode?</strong></summary>

An inode holds file metadata such as owner, permissions, type, size, timestamps and hard link count. For regular files it also helps locate the data.

</details>

<details>
<summary><strong>2. Where does Linux store the filename?</strong></summary>

The parent directory contains an entry that associates the filename with an inode number. Linux resolves each part of a path in turn.

</details>

<details>
<summary><strong>3. Can two filenames have the same inode number?</strong></summary>

Yes. Two hard links to the same file share an inode. Separate filesystems can also use the same inode number for unrelated files.

</details>

<details>
<summary><strong>4. What happens when you rename a file?</strong></summary>

A normal rename within one filesystem preserves the inode. A move across filesystems generally creates a new file at the destination and removes the old name.

</details>

<details>
<summary><strong>5. What happens when you copy a file?</strong></summary>

An ordinary copy to a new filename creates a separate file with its own inode. Appending to the original afterwards leaves the copy unchanged.

</details>

<details>
<summary><strong>6. How do df and du differ?</strong></summary>

`df` reports usage for the mounted filesystem. `du` walks names under a directory. An unlinked file held open can count in `df` while remaining invisible to a normal directory scan.

</details>

<details>
<summary><strong>7. How can a server report “No space left on device” with gigabytes free?</strong></summary>

I check the exact path with `findmnt -T`, then run `df -h` and `df -i` there. If no inodes are available, I look for a directory with many small files. If both resources look healthy, I check the application’s mount environment and filesystem-specific limits.

</details>

<details>
<summary><strong>8. How would you troubleshoot a deleted log that still consumes disk space?</strong></summary>

I run `sudo lsof +L1` and match the device, PID, descriptor and size to the affected service. I use the supported log-reopen procedure, then verify the old descriptor is gone and check available space again.

</details>

<details>
<summary><strong>9. What is a mount point?</strong></summary>

A directory where a filesystem becomes accessible in the Linux directory tree. I use `findmnt -T /var/log` to find the mount serving the logs.

</details>

<details>
<summary><strong>10. How do you prove two names identify the same file?</strong></summary>

I compare both device and inode numbers using `stat -c '%d %i %n' file1 file2`. I use `stat -L` if I want to follow symbolic links and compare their targets.

</details>

<details>
<summary><strong>11. How do mtime and ctime differ?</strong></summary>

Appending data changes both. A permissions change updates ctime while leaving mtime unchanged. Creation time is a separate field.

</details>

<details>
<summary><strong>12. Why can a log rotation problem fill the disk?</strong></summary>

A service may keep writing through an open descriptor to the old log after rotation. I check which file the service has open and confirm that the current log receives new entries after the service reopens it.

</details>

## Study plan

| Time | Activity | Check your understanding |
| --- | --- | --- |
| 10 min | Filesystems and directories | Find the mount that serves `/var/log`. |
| 10 min | Inodes and timestamps | Read the owner, inode and link count from `stat`. |
| 15 min | Lab A | Predict which names still work after removal. |
| 10 min | Lab B and troubleshooting | Explain why a deleted log can remain open using a PID and descriptor. |
| 10 min | Interview practice | Answer the disk-space incident aloud in under 30 seconds. |

### Quick revision

- [ ] Find the mount for a failing path.
- [ ] Explain free space and free inodes separately.
- [ ] Predict which links survive a rename or removal.
- [ ] Explain why a deleted log can still consume storage.
- [ ] Describe how to verify recovery after each incident.

**Next topic** is disk management and LVM. You will connect disks, partitions, physical volumes, volume groups, logical volumes, filesystems and mount points. You will also learn about `/etc/fstab` and how to extend storage.

## References

- [Linux inode metadata](https://man7.org/linux/man-pages/man7/inode.7.html) and [link behavior](https://man7.org/linux/man-pages/man7/symlink.7.html)
- [Removing a name from a filesystem](https://man7.org/linux/man-pages/man2/unlink.2.html)
- [findmnt](https://man7.org/linux/man-pages/man8/findmnt.8.html), [df](https://man7.org/linux/man-pages/man1/df.1.html), [du](https://man7.org/linux/man-pages/man1/du.1.html) and [lsof](https://man7.org/linux/man-pages/man8/lsof.8.html)
