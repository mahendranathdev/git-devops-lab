# EBS volumes and snapshots

## 01  |  Read the EC2 console
Your screenshot shows Test.1 running in Mumbai (ap-south-1), in Availability Zone ap-south-1b. The t2.micro instance passed both displayed status checks. These checks do not verify application health or backups. Recheck the zone before starting.

The Security tab shows SSH on TCP port 22 from one IPv4 address (/32). Attaching storage requires no new inbound ports. Use a limited IAM identity for daily AWS work. The screenshot shows the account root user.

## How storage fits together
EC2 provides compute. Elastic Block Store (EBS) provides a persistent virtual disk. Linux puts a filesystem on the disk and mounts it at a directory. A snapshot captures the blocks written by a particular point in time.

**Live path**  Application writes /mnt/ebs-lab/proof.txt through ext4 to the data volume. The separate root disk holds Linux and must stay untouched.

**Recovery path**  Data volume → snapshot → new volume → read-only mount. A restored volume is an independent copy. Future writes to the original do not change the snapshot.

## Choose a volume
**gp3** is general-purpose SSD storage for this lab. **io2** targets demanding workloads that need consistently high IOPS. **st1** and **sc1** are HDD options for sequential workloads, with sc1 aimed at infrequent access.

IOPS counts operations per second. Throughput measures data transferred per second. Latency measures time per operation. The instance can limit performance even when the volume supports more.

## Lab plan
Use a disposable Linux EC2 instance, sudo access and a new encrypted 2 GiB gp3 data volume. Grow it to 4 GiB. This example uses ext4 on the whole disk without partitions or LVM. Allow extra time for AWS operations. Storage and snapshots can incur charges.

---
# Attach, identify and mount

## 02  |  Record the starting point
Connect to your Linux lab instance. Record the root source and existing devices before attaching anything. Keep this terminal open.
```bash
findmnt -no SOURCE /
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,SERIAL
```
In EC2, open Elastic Block Store > Volumes > Create volume. Select gp3, 2 GiB, encryption and the instance's exact zone. Leave the snapshot field empty. Tag it EBS-Lab. Record its volume ID. When available, choose Actions > Attach volume, select Test.1 and an unused device label.

## Identify the new disk
Repeat lsblk. A console label such as /dev/sdf may appear as /dev/xvdf or an NVMe device. Compare before and after, size, AWS attachment and serial where available. Never rely on size alone.
```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,SERIAL
read -rp "Verified new blank device path: " DISK
lsblk -f "$DISK"
sudo wipefs --no-act "$DISK"
```
**Stop if uncertain.** A blank signature check alone cannot prove a disk is unused. Continue only for the brand-new empty lab disk with no partitions, signatures, mounts or other users. Never format a restored disk. The next command writes filesystem metadata.

## Format once, then mount
```bash
sudo mkfs.ext4 "$DISK"
sudo mkdir -p /mnt/ebs-lab
sudo mount "$DISK" /mnt/ebs-lab
findmnt -M /mnt/ebs-lab
df -hT /mnt/ebs-lab
```
Check that findmnt shows the verified disk and ext4. If mounting failed, stop. Otherwise the next write could land on the root disk.
```bash
echo 'Mumbai EBS lab v1' | sudo tee /mnt/ebs-lab/proof.txt
(cd /mnt/ebs-lab && sha256sum proof.txt) > ~/ebs-proof.sha256
```
Keep the checksum in your home directory, outside the volume being tested.

---
# Persistent mounts and growth

## 03  |  Optional automatic mount
A manual mount lasts until unmount or reboot. For persistence, print the filesystem UUID and back up the configuration. Use an editor to add the example line once, replacing UUID_HERE with the actual value.
```bash
sudo blkid -s UUID -o value "$DISK"
sudo cp -a /etc/fstab /etc/fstab.ebs-lab.$(date +%s)
sudoedit /etc/fstab
```
```text
UUID=UUID_HERE /mnt/ebs-lab ext4 defaults,nofail 0 2
```
On systemd Linux, run the checks below. Fix any errors before rebooting. With nofail, boot can continue if the disk is absent. Applications should still verify the mount before writing.
```bash
sudo systemctl daemon-reload
sudo findmnt --verify --verbose
```

## Take a rollback snapshot
Stop lab writes. Leave the mount directory and unmount cleanly. If busy, check open files with sudo fuser -vm /mnt/ebs-lab and resolve the cause. Do not force it.
```bash
cd ~
sync
sudo umount /mnt/ebs-lab
```
After successful unmount, select the data volume in EC2 > Volumes > Actions > Create snapshot. Name it before-growth. Wait for completion. Remount with sudo mount /mnt/ebs-lab if you added the fstab line. Otherwise use sudo mount "$DISK" /mnt/ebs-lab.

## Grow from 2 to 4 GiB
Select the original volume > Actions > Modify volume. Set 4 GiB and confirm. Wait for optimizing or completed. Verify the correct mounted disk now shows 4 GiB before resizing ext4.
```bash
findmnt -M /mnt/ebs-lab
lsblk -f "$DISK"
lsblk "$DISK"
sudo resize2fs "$DISK"
df -hT /mnt/ebs-lab
(cd /mnt/ebs-lab && sha256sum -c ~/ebs-proof.sha256)
```
Expect proof.txt to report OK. The usable size will be slightly below 4 GiB.

---
# Restore and prove recovery

## 04  |  Make a recovery point
Repeat the clean unmount and snapshot procedure on page 3. Name the new snapshot after-growth. Record its ID and wait for completed. Leave the source unmounted. Keep the checksum on the host.

Snapshots are incremental. Later snapshots generally save changed blocks, and each retained snapshot can recreate its own point in time. Cached writes may be missing. For production databases, coordinate an application-consistent backup with the database owner.

## Avoid duplicate UUIDs
A restored filesystem has the same UUID as the original. For this lab, remove only your lab entry from /etc/fstab if you added it, reload systemd and verify the file. Confirm that the original disk is unmounted. Detach only that data volume in EC2 and keep it available until verification succeeds.

In EC2 > Snapshots select after-growth > Actions > Create volume from snapshot. Choose the same zone as Test.1 and at least 4 GiB. Tag it EBS-Restore. Attach it when available. Check the new volume ID and compare Linux devices again.

## Mount the restored ext4 disk read-only
```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,SERIAL
read -rp "Verified restored device path: " RESTORE
sudo blkid "$RESTORE"
```
Expect ext4. Stop if the filesystem is missing or different. Never run mkfs here. The noload option skips journal replay for this cleanly unmounted ext4 copy.
```bash
sudo mkdir -p /mnt/ebs-restore
sudo mount -t ext4 -o ro,noload "$RESTORE" /mnt/ebs-restore
findmnt -M /mnt/ebs-restore
(cd /mnt/ebs-restore && sha256sum -c ~/ebs-proof.sha256)
```
**Pass condition**  The restored device is mounted read-only and the test file reports OK. This checks the sample file only. A real recovery test also checks application startup and data integrity.

## Clean up
Run sudo umount /mnt/ebs-restore and verify it succeeded. Detach the restored volume. After confirming nothing is needed, delete only the two lab volumes and two lab snapshots by ID. Check for leftover charges. Stopping EC2 alone leaves EBS storage billable.

---
# Troubleshooting and interviews

## 05  |  Diagnose by storage layer
**Disk absent**  Check the instance ID, zone and attachment state. Compare lsblk with the original inventory. Device names may change across boots.

**Disk grew but df did not**  lsblk reports block devices. df reports mounted filesystems. Check the partition, LVM and filesystem layers in that order. For example, if partition 1 on /dev/xvdf needs growth, growpart /dev/xvdf 1 extends that partition. Skip this in the whole-disk lab.

**Different layout**  With LVM, inspect pvs, vgs and lvs. Expand the physical volume and logical volume as needed before the filesystem. For mounted XFS use sudo xfs_growfs /mnt/ebs-lab on the verified XFS mount. For ext4 use resize2fs on the filesystem device.

**Missing files after mount**  Verify the source with findmnt. Mounting over a populated directory hides the underlying files until unmounted. Avoid writing more data while diagnosing.

## Interview practice  |  1 to 10
1. What does EBS provide? Persistent block storage that EC2 can use as a disk.
2. Can I attach across zones? No. Restore a snapshot into the target zone first.
3. What happens on EC2 stop? EBS data remains and storage charges can continue.
4. What happens on termination? Check DeleteOnTermination for each volume.
5. Why use a separate data disk? It can be managed and recovered independently.
6. Is attachment enough? Linux must also mount a usable filesystem for file access.
7. When is mkfs appropriate? Only when intentionally creating a new filesystem.
8. Why mount by UUID? Linux device names can change across boots.
9. What does nofail do? It lets boot continue if an optional mount fails.
10. Why compare lsblk and df? They reveal device size and filesystem capacity separately.

---
# Recovery interview practice

## 06  |  Questions 11 to 20
11. Can I shrink EBS in place? No. Migrate data to a smaller volume and verify it before cutover.
12. What is a snapshot? A point-in-time backup of blocks written to a volume.
13. Do I need to restore every incremental snapshot in order? No. Select the desired recovery point.
14. Will deleting an old snapshot break newer ones? AWS retains blocks still required by other snapshots.
15. Does sync guarantee a consistent database? No. The database may hold unflushed application state.
16. Can I recover just one file? Restore a volume, mount it safely and copy the required file.
17. Why might a restored disk read slowly at first? Blocks may be loaded from snapshot storage on first access.
18. How do I recover in another Region? Copy the snapshot there, check encryption permissions and create a volume in the target zone.
19. Why can a clone confuse automatic mounting? The source and restored filesystem can share a UUID.
20. How do I prove recovery? Verify the mounted device, compare known checksums and test the application.

## Say it in an interview
Practice this answer after completing the lab. Replace the example values with your own observations.

"I attached a new gp3 data volume in the same zone as my EC2 instance. I compared the device inventory before and after attachment, created ext4 and mounted it. I took a snapshot before growing the volume. Once Linux saw 4 GiB, I extended ext4 and checked the available space. I then restored a second snapshot to a new disk and verified a test file against a checksum stored outside the volume."

## AWS documentation  |  Click to open
[Prepare and mount a Linux volume](https://docs.aws.amazon.com/ebs/latest/userguide/ebs-using-volumes.html)
[Extend a Linux filesystem](https://docs.aws.amazon.com/ebs/latest/userguide/recognize-expanded-volume-linux.html)
[Create a consistent snapshot](https://docs.aws.amazon.com/ebs/latest/userguide/ebs-creating-snapshot.html)
[Recover a volume from a snapshot](https://docs.aws.amazon.com/ebs/latest/userguide/ebs-restoring-volume.html)
