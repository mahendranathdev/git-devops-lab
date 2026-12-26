# Day 4 · EBS, S3 and EFS

[Previous day](AWS-EC2.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-05-LOAD-BALANCING.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
A[Data path] --> B{Storage interface?}
B -->|Block| C[EBS device]
C --> D[Optional partition and LVM]
D --> E[Filesystem]
B -->|Objects| F[S3 bucket and key]
B -->|Shared files| G[EFS mount target]
```

| Service | Storage interface | Typical use | First diagnostic |
|---|---|---|---|
| S3 | Object API | Reports and backups | Caller, bucket, object key and policy |
| EBS | Block device in an AZ | VM root or data disk | Device, partition, LVM and filesystem sizes |
| EFS | Shared NFS filesystem | Shared application files | Mount target, DNS, NFS port 2049 and file permissions |

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Trace the disk before changing it

```bash
findmnt -T /var
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
df -hT /var
df -i /var
du -xh --max-depth=1 /var | sort -rh | head
```

On a small lab machine compare source, free blocks, free inodes and directory sizes. Permission errors can make the total incomplete. On large production trees schedule scans carefully.

### 2. Check LVM and remote mounts

```bash
sudo pvs
sudo vgs
sudo lvs -o lv_name,vg_name,lv_size,devices
findmnt -t nfs,nfs4
```

Skip the first three if the VM has no LVM. An empty NFS result means there is no matching mount. An LV can span disks. Never detach a PV because a filesystem appears elsewhere.

### 3. Verify object storage in Floci

```bash
curl -fsS http://127.0.0.1:4566/_floci/health
cat 07-AWS/floci-s3-lab.sh
bash 07-AWS/floci-s3-lab.sh
```

The script creates a unique bucket, uploads a small record, downloads it, compares bytes and removes its objects. Verify the PASS message. A successful emulator call does not prove real IAM enforcement.

## Production troubleshooting

**EFS times out during mount** · Check DNS for the filesystem, a reachable mount target, security groups allowing TCP 2049 and return traffic. A permission error after mounting calls for ownership and access-point checks.

**Root is full but directories look small** · Compare df and du scope. Check deleted files held by open processes using sudo lsof +L1 if installed. Coordinate with the owning process before releasing handles.

## Applied scenario

Use EBS for block storage, S3 for objects and EFS for shared NFS files. For LVM inspect device, partition, physical volume, volume group, logical volume and filesystem in that order. The layer holding unused capacity determines the next operation.

- [ ] **Practical task** • Run `lsblk -f`, `findmnt -T /var`, `df -hT /var`, `df -i /var` and, on LVM hosts, `sudo pvs`, `sudo vgs`, `sudo lvs`. On your Floci host inspect and run [the S3 lab](floci-s3-lab.sh) with `bash 07-AWS/floci-s3-lab.sh`. Expect matching bytes after download.



**Incident practice** • An expanded EBS disk appears in lsblk but df is unchanged. Identify which layer still reports the old size. Back up and verify the device before any resize. An existing filesystem expansion normally needs no new fstab entry.

## 20 interview questions

1. **Why can /var grow with /?** When findmnt shows the same filesystem, the two paths share its free capacity.

2. **Can VFree be zero while df shows free space?** Yes. LVM capacity may be assigned to an LV while files use only part of its filesystem.

3. **XFS versus ext4 growth?** After the underlying device grows, XFS uses xfs_growfs on a mounted path. ext4 uses resize2fs on the device.

4. **Can EBS attach directly across AZs?** The volume and target instance must be in the same AZ. Restore a snapshot into another AZ if needed.

5. **Why use EFS?** Multiple clients can share a file hierarchy through NFS. Check mount targets, port 2049 and file permissions.

6. **Is S3 a normal Linux disk?** It exposes bucket and object APIs. POSIX filesystem behavior cannot be assumed.

7. **How can deleted objects be recovered?** With prior versioning, inspect versions and delete markers. Backups and retention controls may also help.

8. **Why use lifecycle policies?** Transition or expire objects according to retention and retrieval needs.

9. **How do you check a copy?** Compare content or a suitable checksum. Multipart S3 ETags are not always file MD5 hashes.

10. **Why can df show full but du not explain it?** Check deleted open files, hidden mount contents, reserved blocks and filesystem scope.

11. **EBS versus instance store?** EBS is network attached and can persist beyond the instance. Instance store is host-local and ephemeral.

12. **Why gp3?** It allows capacity and provisioned performance to be selected separately within supported limits.

13. **IOPS versus throughput?** IOPS counts operations per second. Throughput counts bytes per second. Request size connects the two.

14. **Why can a larger disk still feel slow?** Check instance EBS limits, queue depth, latency and workload patterns.

15. **How do you make a consistent database backup?** Coordinate writes with database-native backup procedures and test transaction recovery.

16. **What is an S3 prefix?** The leading part of an object key. It can group objects without creating physical directories.

17. **Why block public access?** It helps prevent accidental public exposure from permissive policies or ACLs.

18. **Why can an EFS mount work but writes fail?** Inspect POSIX ownership, access points, mount options and permissions.

19. **How do you prevent wrong-device operations?** Match the EBS volume ID to the guest device and mount point before changing storage.

20. **What does an S3 gateway endpoint solve?** Private service routing. IAM and bucket authorization still apply.
