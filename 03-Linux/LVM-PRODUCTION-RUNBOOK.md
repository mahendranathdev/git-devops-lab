# LVM in production
Rocky Linux / RHEL 9 • DevOps lab • Field guide and interview practice

## 01  |  Which layer is full?

A monitoring server stops writing graphs. The alert says /var is 96% full. Before resizing anything, identify the filesystem serving the actual failing directory. All numbers below are simulated. Use an authorized shell. Commands in diagnostic sections are observational.

```mermaid
flowchart TD
 A["Disk or partition /dev/vdb1"] --> B["Physical volume (PV)"]
 B --> C["Volume group vgmon"]
 C --> D["Logical volume logs"]
 D --> E["XFS mounted at /var"]
 E --> F["Application /var/log"]
```

A PV contributes storage. The VG divides it into physical extents. A standard linear LV maps logical extents to those physical extents. With 4 MiB extents, 10 GiB takes 2,560 extents. A linear LV spanning disks can fail if either disk disappears.

### First five minutes • read only

```bash
hostnamectl --static
findmnt -T /var/log -o TARGET,SOURCE,FSTYPE,OPTIONS
df -hT /var/log
df -i /var/log
lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINTS,SERIAL,WWN
pvs -o pv_name,pv_uuid,vg_name,pv_size,pv_free
vgs -o vg_name,vg_size,vg_free,vg_extent_size
lvs -a -o vg_name,lv_name,lv_size,segtype,lv_attr,devices
journalctl -k -b -p warning --no-pager -n 60
```

If findmnt returns / instead of the intended /var, check for a missing mount first. If it returns NFS, investigate the export. Stop growth work on I/O errors, read-only mounts, partial VGs or unknown encryption, RAID or multipath layers. Capture evidence and involve the storage owner.

## 02  |  A disposable XFS lab

Use a throwaway Rocky Linux VM with lvm2, xfsprogs and util-linux installed. Run as root. Use one shell and stop on any error. Confirm at least 3 GiB free under /var/tmp, no existing vglabdemo and no live data under the new mount. This lab writes only to a new loop-backed image and its new LV. Never substitute a server disk.

### Create a private disk and mount

```bash
df -h /var/tmp
vgs
LAB=$(mktemp -d /var/tmp/lvmlab.XXXXXXXX)
fallocate -l 2G "$LAB/disk.img"
LOOP=$(losetup --find --show "$LAB/disk.img")
losetup "$LOOP"
lsblk -f "$LOOP"
```

Verify the backing path matches the newly created image and there are no signatures. If LVM excludes loop devices, stop and use a dedicated lab VM with an allowed device. Do not disable host device filters.

```bash
pvcreate "$LOOP"
vgcreate vglabdemo "$LOOP"
lvcreate -L 768M -n logs vglabdemo
mkfs.xfs /dev/vglabdemo/logs
mkdir "$LAB/mnt"
mount /dev/vglabdemo/logs "$LAB/mnt"
findmnt -M "$LAB/mnt"
echo 'graph sample' > "$LAB/mnt/probe"
sha256sum "$LAB/mnt/probe" > "$LAB/check"
```

### Observe two separate sizes

```bash
lvextend -L +512M /dev/vglabdemo/logs
lvs vglabdemo
df -hT "$LAB/mnt"
xfs_growfs "$LAB/mnt"
df -hT "$LAB/mnt"
sha256sum -c "$LAB/check"
```

Expected result • The LV reaches 1.25 GiB before df changes. After XFS grows, usable space increases and the checksum reports OK. The simplest cleanup is to discard the VM. For manual cleanup see section 03.

## 03  |  Grow a live filesystem

Example change • /var is a healthy, mounted XFS filesystem directly on /dev/vgmon/logs. The LV is 40 GiB with 38 GiB used. The VG has 24 GiB free. Adding 12 GiB leaves 12 GiB in reserve and reduces usage to roughly 73%. At 1 GiB/day, 85% arrives in about six days. Investigate growth today.

### Preconditions and approved change

Confirm the host, exact mount, backup restore test, service owner, change window and capacity budget. Check the thin or linear type first. These commands assume linear. Save VG metadata off-host as well. Metadata backups do not contain application files.

```bash
findmnt -M /var -o SOURCE,FSTYPE,OPTIONS
lvs -o lv_size,segtype,devices /dev/vgmon/logs
vgs vgmon
vgcfgbackup vgmon
```

Only after confirming the example values, set an absolute target so a retry cannot accidentally add another 12 GiB. Run one step at a time.

```bash
lvextend -L 52G /dev/vgmon/logs
lvs /dev/vgmon/logs
xfs_growfs /var
df -hT /var
```

For mounted ext4 on the same direct LV, use resize2fs /dev/vgmon/logs instead of xfs_growfs. A supported combined alternative is lvextend -r -L 52G /dev/vgmon/logs. Choose one method. If filesystem growth fails, inspect both sizes and fix only the incomplete layer. Never shrink the LV to undo growth. Verify new graph timestamps and application logs.

### Lab cleanup only • destroys the lab

Return to the original lab shell. Check losetup "$LOOP" and lvs -o +devices vglabdemo against your private image. Stop on a mismatch. Run each line separately and verify unmount succeeded before removal.

```bash
umount "$LAB/mnt"
lvremove /dev/vglabdemo/logs
vgremove vglabdemo
pvremove "$LOOP"
losetup -d "$LOOP"
rm -- "$LAB/disk.img" "$LAB/check"
rmdir "$LAB/mnt" "$LAB"
```

## 04  |  No free extents

Example • VMware increased a virtual disk from 100 to 150 GiB. Linux may still see 100 GiB, or a partition may still end at the old boundary. Locate the first layer that has not grown. Use the approved storage rescan procedure if the guest still sees the old size.

```bash
lsblk -b -o NAME,SIZE,TYPE,FSTYPE,SERIAL,WWN
pvs --units g -o pv_name,vg_name,pv_size,pv_free
vgs --units g
```

### Path A • whole disk PV

If pvs identifies /dev/vdb itself and the guest sees the new disk size, back up the VG metadata and use the following approved change. A partitioned PV needs path B instead.

```bash
pvresize /dev/vdb
pvs /dev/vdb
vgs vgmon
```

### Path B • final partition PV

Assume /dev/vdb1 is the final partition, contiguous free space follows it and growpart is installed. Back up the partition table and VG metadata externally. Preview first. Reject any start-sector change. Do not proceed if the kernel cannot adopt the new partition size.

```bash
sfdisk --dump /dev/vdb
growpart -N /dev/vdb 1
```

After review, run growpart /dev/vdb 1 and verify with lsblk -b /dev/vdb. Only once partition 1 is larger, run pvresize /dev/vdb1. Verify vgs before extending the LV.

### Path C • new disk

Match a persistent by-id path to the approved inventory WWN and confirm exclusive ownership, no existing use, no children and no signatures. A blank signature scan alone cannot prove ownership. Never initialize a missing PV, SAN path or existing data disk.

```bash
lsblk -f
ls -l /dev/disk/by-id/
# Set NEW to the verified spare disk path first
wipefs -n "${NEW:?set NEW first}"
```

Only on an approved unused disk, run pvcreate "$NEW" followed by vgextend vgmon "$NEW". Check pvs and vgs, then follow section 03. The VG now depends on another device. Document the new failure domain.

## 05  |  When more disk will not fix it

### 1. df is high but du is low

```bash
findmnt -T /var/log
df -hT /var/log
lsof -nP +L1
```

Look for a large unlinked file held by a process on the affected device. A deleted 15 GiB log can remain allocated until its final descriptor closes. Arrange a supported log reopen or controlled service restart. Recheck df and log delivery. Never truncate arbitrary process descriptors. Also check for files hidden beneath another mount.

### 2. No space left despite free GiB

```bash
df -i /var
du -x --inodes --max-depth=1 /var | sort -nr | head
```

A high inode count can indicate a runaway queue of tiny files. Directory scans can create substantial load. Run off-peak and narrow the path first. Confirm ownership and retention before draining a queue. If inodes are healthy, inspect quotas and thin pool usage.

### 3. Container writes fail

```bash
docker info --format '{{.DockerRootDir}}'
docker system df -v
docker inspect --format '{{json .Mounts}}' monitoring
```

Use the actual container name. Run findmnt -T on the host source of the failing bind mount or volume. A database bind mount may live outside Docker's data root. Inspect log rotation and retention. Avoid broad volume pruning.

### 4. Read-only filesystem or I/O errors

```bash
findmnt -T /var -o SOURCE,TARGET,OPTIONS
journalctl -k -b --no-pager -n 200
dmsetup ls --tree
```

Correlate device resets, XFS shutdown messages and datastore alarms. Reduce writes, coordinate failover and preserve logs. Restore path health before planning offline checks. Never run filesystem repair on a mounted production filesystem or force a read-write remount to clear an alarm.

## 06  |  Snapshots and thin pools

### Classic snapshot • lab exercise

Run before section 03 cleanup. Confirm more than 256 MiB free in vglabdemo. The probe is static. For a real database, arrange an application-consistent checkpoint or native backup with its owner. A snapshot alone may be crash-consistent only.

```bash
sync
lvcreate -s -L 256M -n before /dev/vglabdemo/logs
lvs -a -o lv_name,origin,lv_size,data_percent vglabdemo
dd if=/dev/zero of="$LAB/mnt/change" bs=1M count=48 conv=fsync
lvs -a -o lv_name,origin,lv_size,data_percent vglabdemo
```

Observe changed blocks consuming snapshot capacity. The percentage depends on filesystem activity. A full classic copy-on-write snapshot becomes invalid. Remove the lab snapshot with lvremove /dev/vglabdemo/before before cleanup. A merge can discard newer writes. Test recovery on a separate copy.

### Thin pool • several services at risk

```bash
lvs -a -o vg_name,lv_name,segtype,pool_lv,data_percent,metadata_percent
lvs -o lv_name,seg_monitor
vgs -o vg_name,vg_free
systemctl is-active lvm2-monitor
lvmconfig --type current activation/thin_pool_autoextend_threshold
```

Example • A guest shows 40% used while the shared pool shows Data% 94 and Meta% 68. Physical allocation is shared across guests and snapshots. Slow heavy writers and check the pool before growing any individual thin LV.

For a healthy pool with adequate VG space, an approved data extension might use lvextend -L +20G vgmon/pool. For metadata pressure, separately assess lvextend --poolmetadatasize +256M vgmon/pool. Examples are independent. Verify both percentages and monitoring afterward. If already failed or read-only, escalate for recovery instead.

Example policy • Alert at 75% and page at 90% for either metric, adjusted for growth rate and response time. Autoextension needs monitoring, an enabled threshold below 100 and spare VG extents. Test alerts in a lab. Keep backups outside the pool.

## 07  |  Boot, migration and recovery

### Dracut waits for a deleted swap LV

```bash
cat /proc/cmdline
lvs -o vg_name,lv_name,lv_path
swapon --show
blkid
grep -Ev '^[[:space:]]*(#|$)' /etc/fstab
grubby --info=ALL
findmnt --verify --verbose
```

Run full checks on the booted RHEL host. Rescue environments may lack tools. Compare rd.lvm.lv, resume and fstab with actual LV names and UUIDs. If only a retired swap LV is stale, use a console and test removing only its confirmed obsolete argument for one boot. Preserve root, encryption and valid resume settings.

After a successful test, back up boot entries and fstab. Example only for an exact match on a retired vgmon/oldswap entry, with a known good fallback kernel available.

```bash
grubby --update-kernel="$(grubby --default-kernel)" \
  --remove-args="rd.lvm.lv=vgmon/oldswap"
grubby --info=ALL
```

Reconcile any stale fstab and resume references separately. Validate fstab, reload systemd after edits and verify the next planned boot with console access. Confirm root, swap policy and application mounts. Never remove a root reference to bypass a failed disk.

### Missing PV versus planned retirement

```bash
pvs -a -o pv_name,pv_uuid,vg_name,pv_free
lvs -a -o lv_name,lv_attr,devices
lsblk -o NAME,SIZE,SERIAL,WWN
vgcfgrestore --list vgmon
```

If a PV is missing, compare the expected UUID and disk identity with storage inventory. Check paths and device visibility. Avoid pvcreate, vgreduce --removemissing or metadata restoration on the live VG. Recover the original path or work from clones with a recovery specialist.

For planned retirement of healthy linear storage, first verify backups, destination membership and enough usable extents. Example • pvmove /dev/vdb /dev/vdc can increase latency. Monitor lvs -a -o +devices. Only after pvs -o +pv_used shows zero allocation on the source and all mappings agree, use vgreduce vgmon /dev/vdb. Recheck the VG before detaching.

## 08  |  Change review and interview practice

### Reclaiming space from XFS

On Rocky/RHEL 9, plan a smaller replacement filesystem. Confirm used space plus headroom fits, preserve ACLs, extended attributes, ownership and SELinux labels. Copy using an application-aware method. Stop writers for final synchronization. Validate data and mount UUID, test the service, and retain the original LV until acceptance. If writes resume, reconcile new data before rollback. Never cut the underlying LV first.

### Sample change record

- Impact • Graph ingestion delayed. No kernel errors. /var measured 38 of 40 GiB.
- Evidence • Linear LV, XFS, 24 GiB VG free. Record backup ID, restore test and approver.
- Plan • Grow to 52 GiB. Stop on any mismatch. Preserve 12 GiB in VG.
- Acceptance • Confirm df, lvs, vgs and two successful polling cycles. Check alert recovery.
- Follow-up • Find the growth source, adjust retention and forecast next threshold.

### Interview questions 1 to 10

1. What does a PV provide? A block device initialized for LVM allocation.
2. How does a VG differ from an LV? The VG pools extents. The LV exposes a block device.
3. How many 4 MiB extents make 1 GiB? 256, because 1024 divided by 4 is 256.
4. Why can df show full when vgs shows free? The VG reserve has not been allocated to that filesystem.
5. How do you locate the LV for an application? Start with findmnt -T on its path, then trace lsblk and lvs.
6. What does +5G mean? Add 5 GiB. Without the plus sign, 5G specifies a target size.
7. Why avoid allocating 100%FREE? It leaves no VG reserve for other volumes, emergencies or snapshots.
8. Why is df unchanged after lvextend? Check whether the correct filesystem grew and whether the application uses that mount.
9. How do you grow mounted XFS? Verify the larger underlying device and run xfs_growfs against its mount point.
10. How does ext4 growth differ? resize2fs takes the filesystem device. Shrink requires an offline procedure.

## 09  |  Scenario interview practice

11. What if a VMware expansion is invisible? Check the guest disk size, partition boundary, PV size, VG free space, LV and filesystem in order.
12. When does pvresize help? When the existing PV's underlying block device is already larger.
13. Why can a deleted log consume space? A process still holds it open. Identify the owner with lsof +L1.
14. Why might a small file creation fail? Check inode pressure, quotas, mount flags and the pool backing the filesystem.
15. Can a snapshot replace a backup? No. It shares storage failure risks with the origin and needs capacity monitoring.
16. What can exhaust a thin pool? Data blocks or metadata. Monitor both and leave room for extension.
17. How do you safely retire a PV? Migrate extents, prove zero allocation, remove VG membership, verify mappings and then detach.
18. What does vgcfgbackup protect? VG configuration. Recover file contents from a separate data backup.
19. Why might a swap rename break boot? Early boot or fstab may still reference the old LV or resume device.
20. What proves recovery? Correct storage sizes, healthy kernel logs, successful application writes and a cleared alert over multiple checks.

### One-minute interview answer

“When a monitoring server reports low space, I first map the failing path to its mount. I check blocks, inodes, deleted logs and kernel errors. If the filesystem is healthy and its linear LV has enough VG reserve, I confirm the backup and agree on a target size. I extend the LV, grow the correct filesystem and verify that new monitoring samples arrive. I then investigate why usage increased.”

### Further reading

- [Red Hat Enterprise Linux 9 • Configuring and managing logical volumes](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/configuring_and_managing_logical_volumes/)
- [LVM thin provisioning and pool recovery](https://man7.org/linux/man-pages/man7/lvmthin.7.html)
- [lvextend options](https://man7.org/linux/man-pages/man8/lvextend.8.html)
- [XFS growth](https://man7.org/linux/man-pages/man8/xfs_growfs.8.html)

Check installed manuals before a change. These are practice scenarios, not live server observations.
