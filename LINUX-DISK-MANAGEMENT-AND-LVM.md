# Topic 5 | Disk management and LVM

[Previous lesson · Filesystems and inodes](LINUX-FILESYSTEMS-AND-INODES.md) · Rocky Linux 9 and RHEL 9 · Bash

A monitoring server reports that `/var/log` is 95% full. A colleague says the server has 30 GiB free. Both reports can be true. The 30 GiB may be **unallocated space in a volume group**. The log filesystem cannot use that capacity until you assign some to its logical volume and grow the filesystem.

[Storage layers](#storage-layers) · [Inspect a server](#inspect-a-server) · [Practice lab](#practice-lab) · [Persistent mounts](#persistent-mounts) · [Troubleshooting](#troubleshooting) · [Interview practice](#interview-practice)

## Storage layers

Disk management covers how Linux discovers storage, divides it, makes filesystems and connects them to directories. **Logical Volume Manager (LVM)** lets you pool storage and allocate it to block devices that you can resize. A filesystem can also live on an ordinary partition without LVM.

```mermaid
flowchart TD
    D["Disk A"] --> P["GPT partition"]
    P --> PV1["Physical volume A"]
    E["Dedicated disk B"] --> PV2["Physical volume B"]
    PV1 --> VG["Volume group: vg_ops"]
    PV2 --> VG
    VG --> L1["Logical volume: logs"]
    VG --> L2["Logical volume: app"]
    VG --> R["Free extents"]
    L1 --> X["XFS mounted at /var/log"]
    L2 --> Y["ext4 mounted at /srv/app"]
```

| Layer | What it does | Example or check |
| --- | --- | --- |
| Disk | A physical or virtual block device | `/dev/sdb`, `/dev/vdb`, `/dev/nvme0n1` |
| Partition table | Records where partitions begin and end | GPT is common on modern disks. MBR is a legacy format. |
| Partition | A range of sectors on a disk | `/dev/sdb1` or `/dev/nvme0n1p1` |
| PV · physical volume | A whole block device or partition initialized for LVM | `pvs` shows PSize and PFree |
| VG · volume group | A pool of space contributed by PVs | `vgs` shows VSize and VFree |
| LV · logical volume | A virtual block device allocated from a VG | `/dev/vg_ops/logs` |
| Filesystem | Organizes directories, inodes and file contents | XFS or ext4 |
| Mount point | Directory where applications access that filesystem | `/var/log` |

**Partition names.** On `/dev/sdb1`, the final 1 identifies partition 1. On `/dev/nvme0n1p1`, the final `p1` does the same. Device letters can change. Check size, model, serial, existing signatures and mounts before choosing a device.

### How LVM allocates space

A VG divides usable PV space into **physical extents (PEs)**. An LV contains **logical extents (LEs)** that map to physical storage. In an ordinary linear LV, each LE maps to one PE. Check the actual extent size with `sudo vgdisplay`. At 4 MiB per extent, a 512 MiB LV needs 128 extents. Growing it by 256 MiB needs 64 more.

Imagine a VG with 100 GiB of usable capacity. Its application LV has 50 GiB and its logs LV has 20 GiB. Growing logs by 10 GiB changes the allocation as follows.

| Reading | Before | After LV growth | After filesystem growth |
| --- | ---: | ---: | ---: |
| VG capacity | 100 GiB | 100 GiB | 100 GiB |
| Application LV | 50 GiB | 50 GiB | 50 GiB |
| Logs LV | 20 GiB | 30 GiB | 30 GiB |
| VG free | 30 GiB | 20 GiB | 20 GiB |
| Logs filesystem capacity, approximate | 20 GiB | 20 GiB | 30 GiB |

Filesystem metadata and rounding affect reported capacity. A linear LV spanning disks provides no redundancy by itself. A failed PV can make a spanning LV unusable.

## Inspect a server

Start with these read-only commands. If your system does not use LVM, the LVM reports may be empty.

```bash
lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL
sudo fdisk -l
sudo blkid
findmnt -T /var/log -o TARGET,SOURCE,FSTYPE,OPTIONS
df -hT /var/log
df -i /var/log
sudo pvs -o pv_name,vg_name,pv_size,pv_free
sudo vgs -o vg_name,vg_size,vg_free,vg_extent_size
sudo lvs -a -o lv_name,vg_name,lv_size,segtype,devices
```

| Question | Where to look |
| --- | --- |
| Did Linux detect the disk? | `lsblk` lists devices. `fdisk -l` reports partition tables. |
| Which filesystem contains the logs? | `findmnt -T` shows the actual mount. If TARGET is `/`, the logs share the root filesystem. |
| Is it full of data or out of inodes? | Compare Avail in `df -hT` with IFree in `df -i`. |
| Which device holds the filesystem? | Match SOURCE to `lsblk`. A mapper path can also represent encryption. Confirm the LV with `lvs`. |
| Can this VG supply another 10 GiB? | Check VFree on the specific VG and the LV layout. Free space in a different VG cannot directly extend this LV. |
| Which disk holds each LV? | Read the devices column of `lvs`. Use `pvdisplay`, `vgdisplay` and `lvdisplay` for details. |

### Try reading this example

```text
NAME            TYPE   SIZE FSTYPE      MOUNTPOINTS
vda             disk    64G
├─vda1          part     1G xfs         /boot
└─vda2          part    63G LVM2_member
  ├─os-root     lvm     40G xfs         /
  └─os-logs     lvm     12G xfs         /var/log
```

Both LVs use the partition `vda2`. The filesystem for the logs is on `/dev/os/logs`. The PV itself contains LVM metadata. Formatting `vda2` would damage both LVs. Check `sudo vgs os` for usable free extents instead of calculating from rounded disk sizes.

## Practice lab

**Goal** Build a 512 MiB XFS volume, grow it to 768 MiB, prove a file survived and remove the temporary storage. This example uses an entire loop device as a PV, so it requires no repartitioning.

> Use a disposable Rocky Linux 9 VM with sudo, working loop devices, device mapper and at least 3 GiB free on `/var/tmp`. Keep the VM separate from production storage. The lab changes LVM metadata. Never replace the generated loop device with a real disk. Do not add this temporary mount to `/etc/fstab`.

### Step 1. Check prerequisites

```bash
df -h /var/tmp
rpm -q lvm2 xfsprogs util-linux
sudo losetup --find
sudo pvs
sudo vgs
sudo lvs
```

If packages are missing, install them in the practice VM and repeat the checks.

```bash
sudo dnf install lvm2 xfsprogs util-linux
```

### Steps 2 to 8. Run this entire block once in Bash

The parentheses keep variables local to a subshell. `set -euo pipefail` stops the lab when a required command fails. Save the printed Work, VG and Loop values in case you need to investigate a failure. Cleanup at the end deliberately removes the test volume and its test file.

```bash
(
  set -euo pipefail
  sudo -v
  # 2. Allocate a private backing file and attach it to a free loop device.
  work=$(mktemp -d /var/tmp/lvmstudy.XXXXXXXX)
  img="$work/disk.img"
  mnt="$work/data"
  vg="study_${work##*.}"
  lv="/dev/$vg/logs"
  printf 'Work=%s VG=%s\n' "$work" "$vg"
  mkdir "$mnt"
  fallocate -l 2G "$img"
  loop=$(sudo losetup --find --show "$img")
  printf 'Loop=%s\n' "$loop"
  [[ $loop == /dev/loop[0-9]* ]]
  sudo losetup -j "$img" | grep -F "$loop:"

  # 3. Initialize the PV, create the pool and allocate the LV.
  sudo pvcreate "$loop"
  sudo vgcreate "$vg" "$loop"
  sudo lvcreate -L 512M -n logs "$vg"
  sudo pvs "$loop"
  sudo vgs "$vg"
  sudo lvs "$vg"

  # 4. Create XFS once, on the fresh LV only. Mount and verify.
  sudo mkfs.xfs "$lv"
  sudo mount "$lv" "$mnt"
  findmnt -M "$mnt"

  # 5. Write a test record and measure filesystem capacity.
  printf 'first check OK\n' | sudo tee "$mnt/check.txt"
  df -hT "$mnt"

  # 6. Grow only the block device. Compare lvs with df.
  sudo lvextend -L +256M "$lv"
  sudo lvs "$vg"
  df -hT "$mnt"

  # 7. Grow the mounted filesystem and check the original record.
  sudo xfs_growfs "$mnt"
  df -hT "$mnt"
  sudo vgs "$vg"
  sudo grep -Fx 'first check OK' "$mnt/check.txt"

  # 8. Remove only the temporary lab resources, in reverse order.
  sudo umount "$mnt"
  sudo lvremove -y "$lv"
  sudo vgremove "$vg"
  sudo pvremove "$loop"
  sudo losetup -d "$loop"
  rm -- "$img"
  rmdir -- "$mnt" "$work"
)
```

### What should change?

| Checkpoint | Expected observation | Explanation |
| --- | --- | --- |
| Step 2 | A path such as `/dev/loop3` and its backing file | A loop device exposes a file as a block device. Your number will vary. |
| Step 3 | `lvs` reports 512 MiB, the VG has just under 1.5 GiB free | LVM reserves some space for metadata and alignment. |
| Step 4 | `findmnt` reports XFS on the new mount | The empty directory now exposes the new filesystem. |
| Step 6 | `lvs` reports 768 MiB, `df` still reports the original capacity | LVM has extended the block device only. |
| Step 7 | `df` shows an increase, VFree falls by 256 MiB compared with step 3 and `first check OK` appears | XFS can now use the added capacity and the test record remains readable. |
| Step 8 | The temporary VG and loop mapping disappear | You can compare `sudo vgs` and `sudo losetup -a` with the starting state. |

**If the lab stops early**, the subshell exits and resources may remain. Inspect `sudo losetup -a`, `sudo lvs -o +devices`, `sudo pvs` and `findmnt`. Match the printed work directory, VG and loop device before doing anything. If the VM rejects loop devices, keep its storage filters intact. Reverting the disposable VM to its pre-lab snapshot is a simple recovery option. Never run the cleanup lines with guessed device names.

## Growing a real volume

The examples below use an **illustrative** linear LV `/dev/vg_ops/logs` mounted at `/var/log`. Use the actual names from your checks. Plan an approved change, verify a restorable backup and record the old sizes. Thin pools, encryption and RAID may need additional steps.

```mermaid
flowchart TD
    A["Confirm source and mount"] --> B{"Enough VG free space?"}
    B -->|Yes| C["Extend the LV"]
    B -->|No| D{"Where is new capacity?"}
    D -->|Bigger existing device| E["Grow partition if needed, then pvresize"]
    D -->|New blank device| F["Create PV and extend VG"]
    E --> G["Recheck VFree"]
    F --> G
    G --> B
    C --> H{"Filesystem type?"}
    H -->|XFS| I["xfs_growfs on mount point"]
    H -->|ext4| J["resize2fs on LV device"]
    I --> K["Verify size and application writes"]
    J --> K
```

### Case 1. The VG already has enough space

Confirm the mount, filesystem type, LV layout and VFree first.

```bash
findmnt -T /var/log -o SOURCE,TARGET,FSTYPE,OPTIONS
sudo lvs -o lv_path,lv_size,segtype,devices vg_ops
sudo vgs vg_ops
df -hT /var/log
```

Choose **one** of the following approaches. Each example requests another 10 GiB. Running them all would request multiple increases.

**Option A.** For a supported filesystem, ask LVM to grow both layers.

```bash
sudo lvextend -r -L +10G /dev/vg_ops/logs
```

**Option B.** For mounted XFS, grow the device and filesystem separately.

```bash
sudo lvextend -L +10G /dev/vg_ops/logs && sudo xfs_growfs /var/log
```

**Option C.** For ext4 with online growth support, pass the LV device to the filesystem tool.

```bash
sudo lvextend -L +10G /dev/vg_ops/logs && sudo resize2fs /dev/vg_ops/logs
```

Verify the result after any option. If filesystem growth fails, the LV may already be larger. Check both sizes before you retry. Repeating `+10G` can allocate another 10 GiB.

```bash
sudo lvs /dev/vg_ops/logs
sudo vgs vg_ops
df -hT /var/log
findmnt -T /var/log
```

Confirm the service is writing current log entries and that the monitoring alert clears.

| Syntax | Meaning |
| --- | --- |
| `-L +10G` | Add 10 GiB to the current LV size. |
| `-L 30G` | Request a final LV size of 30 GiB. `lvextend` only grows an LV. |
| `-l +100%FREE` | Request all remaining free extents. This consumes the VG reserve for an ordinary linear LV. |
| `-r` or `--resizefs` | Also request filesystem resizing through a supported helper. |

### Case 2. A hypervisor or cloud provider enlarged the existing disk

1. Verify the new disk size in `lsblk`. If the guest still sees the old size, resolve device discovery first.
2. Use `sudo pvs` to see if the PV uses the whole disk or a partition.
3. For a partition-backed PV, extend that partition into contiguous free space first. Preserve its start sector. Confirm that the kernel sees the new partition size before continuing.
4. Run `pvresize` on the actual PV. Check VFree and follow Case 1 once.

For example, only when `/dev/vdb2` is the verified PV and adjacent space is available, preview the partition growth with `growpart` from `cloud-utils-growpart`.

```bash
lsblk /dev/vdb
sudo parted /dev/vdb unit s print free
sudo growpart -N /dev/vdb 2
```

Review the dry run and partition table backup first. These next commands modify the partition and PV. Run each separately and verify the new size before proceeding.

```bash
sudo growpart /dev/vdb 2
lsblk /dev/vdb
sudo pvresize /dev/vdb2
sudo vgs
```

If the PV is the whole disk `/dev/vdb`, skip partition changes and run `sudo pvresize /dev/vdb` after the guest detects the larger device. Do not run `pvcreate` again on an existing PV.

### Case 3. A new blank disk is available

Confirm the disk identity against the attachment record. Inspect its children, mounts, signatures and any existing LVM or RAID membership. A blank signature report alone does not prove that the disk is disposable.

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL
sudo pvs
sudo wipefs --no-act /dev/vdc
```

The following example assumes `/dev/vdc` is an approved, unused whole disk. **PV initialization writes metadata.** Stop if the identity or ownership is uncertain. Do not force past signature warnings.

```bash
sudo pvcreate /dev/vdc && sudo vgextend vg_ops /dev/vdc
sudo pvs
sudo vgs vg_ops
```

The VG now has more capacity. The LV and filesystem are unchanged until you complete Case 1. Consider the availability impact before spanning multiple disks.

## Persistent mounts

A manual mount lasts until unmount or reboot. On a persistent server, `/etc/fstab` describes filesystems to mount during boot. Use a filesystem UUID from `blkid`. The PV UUID and LV UUID identify different objects.

**Separate example.** Assume a permanent XFS LV called `/dev/vg_ops/archive` already contains the filesystem you want to mount. Never use the temporary loop device from the lab. Check that the destination is empty and that neither the device nor mount point is already configured.

```bash
sudo blkid /dev/vg_ops/archive
sudo mkdir -p /srv/archive
sudo ls -la /srv/archive
findmnt -M /srv/archive
findmnt --fstab
sudo cp -a /etc/fstab "/etc/fstab.before-lvm.$(date +%Y%m%d-%H%M%S)"
sudoedit /etc/fstab
```

Add one line with the **actual filesystem UUID**. The example is for XFS.

```text
UUID=REPLACE_WITH_FILESYSTEM_UUID  /srv/archive  xfs  defaults  0  0
```

| Field | Meaning |
| --- | --- |
| UUID | Identifies the filesystem even if its device name changes. |
| /srv/archive | Directory where the files will appear. Mounting over existing files hides them until unmounted. |
| xfs | Filesystem type, matching `blkid`. |
| defaults | Standard mount options. Choose any service-specific options deliberately. |
| First 0 | Skip the legacy dump backup flag. |
| Second 0 | Skip boot-time fsck ordering for this XFS example. |

Validate before rebooting. Resolve errors before moving on. For this previously unmounted archive, test only the new entry.

```bash
sudo findmnt --verify --verbose
sudo systemctl daemon-reload
sudo mount /srv/archive
findmnt -M /srv/archive -o TARGET,SOURCE,FSTYPE,OPTIONS
df -hT /srv/archive
```

If validation or mounting fails, fix the line or restore your saved configuration, reload systemd and validate again. Verify both source and target. A successful `df` on an unmounted directory can show the parent filesystem.

## Troubleshooting

### The disk alert returns every week

Growth buys time. Compare log generation, retention and rotation against expected traffic. Start with the actual failing path. Directory scans can generate I/O, so keep them scoped to the suspect directory.

```mermaid
flowchart TD
    A["Application cannot write"] --> B{"Expected mount present?"}
    B -->|No| C["Check mount failure and parent filesystem"]
    B -->|Yes| D{"Free inodes?"}
    D -->|No| E["Investigate tiny files and retention"]
    D -->|Yes| F{"Free space?"}
    F -->|No| G["Inspect usage and deleted open logs"]
    F -->|Yes| H["Check quotas, read-only state and errors"]
    G --> I["Fix growth cause and plan capacity"]
```

```bash
findmnt -T /var/log
df -hT /var/log
df -i /var/log
sudo du -xh --max-depth=1 /var/log | sort -hr | head
sudo du --inodes -x --max-depth=1 /var/log | sort -nr | head
sudo lsof +L1
sudo journalctl -k -b -p warning --no-pager | tail -50
```

| Symptom | First action |
| --- | --- |
| Insufficient free extents | Check VFree in the correct VG and any RAID or stripe constraints. |
| Wrong mount source | Investigate the failed mount before changing capacity. Files written to the underlying directory can fill the parent filesystem. |
| Large log removed but space unchanged | Match an open deleted file to its PID and device. Follow the service's supported log-reopen procedure. |
| Read-only filesystem or I/O errors | Preserve logs, check storage health and investigate the cause before attempting writes or repairs. |
| Mount target busy | Inspect child mounts and open references. Avoid forcing an unmount on an active application. |

### Shrinking, snapshots and thin provisioning

- **XFS on Rocky Linux 9** supports growth. To use a smaller device, plan a migration, verify the copy and preserve a rollback option.
- **ext4** can shrink offline. A safe plan includes a tested backup, unmount, filesystem check, filesystem shrink and verification before reducing the LV. Reducing the device first can destroy data.
- **Classic snapshots** share unchanged blocks with their origin. Monitor snapshot usage, coordinate application consistency and keep a separate backup.
- **Thin provisioning** allows virtual sizes larger than the physical pool. Monitor pool data and metadata. A full pool can affect multiple LVs.

## Interview practice

Answer each question aloud, then expand it to compare your explanation.

<details>
<summary><strong>1. What is LVM and why use it?</strong></summary>

LVM pools block storage and lets me allocate logical volumes from that pool. For example, I can extend a log volume using free VG capacity without repartitioning the disk.

</details>

<details>
<summary><strong>2. Explain PV, VG and LV in one example.</strong></summary>

I initialize an unused disk as a PV, add it to a VG and allocate a 20 GiB LV. I put a filesystem on the LV and mount it where the application expects its data.

</details>

<details>
<summary><strong>3. Is partitioning required for LVM?</strong></summary>

No. A PV can use a whole dedicated disk or an individual partition. I check the existing layout and the server build standard first.

</details>

<details>
<summary><strong>4. What are PE and LE?</strong></summary>

A physical extent is an allocation unit on a PV. A logical extent is a corresponding unit in an LV. With a 4 MiB extent size, 1 GiB needs 256 logical extents.

</details>

<details>
<summary><strong>5. How do you locate the disk behind /var/log?</strong></summary>

I start with `findmnt -T /var/log`, trace the source with `lsblk` and use `sudo lvs -o +devices` and `sudo pvs` to identify any backing PVs.

</details>

<details>
<summary><strong>6. Why can df report 95% usage when vgs shows 30 GiB free?</strong></summary>

The filesystem has little space left within its allocation. The VG still has unallocated space. I check the specific LV and filesystem before deciding how much to add.

</details>

<details>
<summary><strong>7. How would you extend a mounted XFS volume by 10 GiB?</strong></summary>

I confirm the mount, LV and VG free space, verify the backup, then extend the LV by `+10G` and run `xfs_growfs` on the mount point. I verify with `lvs`, `df -hT` and application writes.

</details>

<details>
<summary><strong>8. What does the plus sign in -L +10G mean?</strong></summary>

It adds 10 GiB. An LV starting at 20 GiB becomes 30 GiB. Without the plus sign, 10 GiB is an absolute target and lvextend will not shrink a 20 GiB LV.

</details>

<details>
<summary><strong>9. What is the difference between vgextend and lvextend?</strong></summary>

`vgextend` adds PV capacity to the pool. `lvextend` assigns capacity from that pool to an LV. The filesystem also needs to grow.

</details>

<details>
<summary><strong>10. The VM disk grew but VFree did not. What do you check?</strong></summary>

I compare the disk size, partition boundary and PV size. I extend the partition if needed, then use `pvresize` on the existing PV and recheck the VG.

</details>

<details>
<summary><strong>11. Why might lvs show a bigger volume while df shows the old size?</strong></summary>

The device may have grown while the filesystem stayed the same size. I confirm the actual mount source and complete the filesystem resize without allocating the increment twice.

</details>

<details>
<summary><strong>12. Can you shrink an XFS filesystem on Rocky Linux 9?</strong></summary>

No supported in-place shrink is available there. I would provision a smaller filesystem, migrate the data with metadata preserved, verify it and plan a controlled cutover.

</details>

<details>
<summary><strong>13. How does ext4 differ from XFS when resizing?</strong></summary>

Both support online growth in common configurations. ext4 also supports offline shrinking. The filesystem must fit the smaller LV before its underlying device is reduced.

</details>

<details>
<summary><strong>14. How would you mount a filesystem permanently?</strong></summary>

I confirm its filesystem UUID and type, back up fstab, add the entry, verify it with findmnt, reload systemd, mount the target and verify the source.

</details>

<details>
<summary><strong>15. Why does umount report target is busy?</strong></summary>

A shell may be inside the mount, a process may have an open file, or another filesystem may be mounted beneath it. I inspect `findmnt -R` and `fuser -vm` on the mount and coordinate release of the references.

</details>

<details>
<summary><strong>16. Is a snapshot a backup?</strong></summary>

A classic LVM snapshot preserves a point-in-time view using copy-on-write storage. It can become invalid if its reserved space fills, and it shares storage failure risks with the origin. I maintain an independent, tested backup.

</details>

<details>
<summary><strong>17. Does LVM automatically protect against disk failure?</strong></summary>

A linear LV has no built-in redundancy. I evaluate the underlying storage or an appropriate RAID layout and keep backups for recovery.

</details>

<details>
<summary><strong>18. What if a thin volume shows free space but writes start failing?</strong></summary>

I check both Data% and Meta% on its thin pool using `sudo lvs -a -o lv_name,segtype,data_percent,metadata_percent`. I address pool capacity before promising additional virtual space.

</details>

## Revision checklist

- [ ] Explain which layer each of `lsblk`, `pvs`, `vgs`, `lvs` and `df` measures.
- [ ] Draw the path from a disk to a mounted directory.
- [ ] Predict how VFree, LSize and filesystem size change at steps 6 and 7.
- [ ] Explain when you use `pvresize` and when you use `vgextend`.
- [ ] Explain why you should check both layers after a partial resize failure.
- [ ] Describe how to verify a new fstab entry before rebooting.

**Next lesson** is systemd and service management. A useful connection is how to make sure a storage mount is ready before a service starts writing logs.

## Further reading

- [Rocky Linux administration guide · File systems](https://docs.rockylinux.org/books/admin_guide/07-file-systems/)
- [Red Hat Enterprise Linux 9 · Basic logical volume management](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/configuring_and_managing_logical_volumes/basic-logical-volume-management_configuring-and-managing-logical-volumes)
- [Red Hat Enterprise Linux 9 · Managing file systems](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_file_systems/)
- [Loop devices and losetup](https://man7.org/linux/man-pages/man8/losetup.8.html) · [Growing XFS](https://man7.org/linux/man-pages/man8/xfs_growfs.8.html)
