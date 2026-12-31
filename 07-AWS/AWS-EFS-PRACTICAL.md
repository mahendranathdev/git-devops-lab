# 1 · EFS shared Linux storage

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Prove two machines share one file without copying it. EBS presents a block device. EFS exposes a managed NFS filesystem. S3 stores objects under keys.

```mermaid
flowchart TD
 A[EC2 client A] -->|TCP 2049| M[Mount target A]
 B[EC2 client B] -->|TCP 2049| N[Mount target B]
 M --> F[Regional EFS]
 N --> F
```

## Local practice first

On Linux with Docker, create a unique local volume and mount it in two short-lived containers. This tests shared data on one Docker host. It does not simulate NFS, VPC routing or multi-zone durability.

```bash
V=$(docker volume create)
docker run --rm -v "$V:/share" alpine:3.21 sh -c 'echo client-A > /share/proof'
docker run --rm -v "$V:/share:ro" alpine:3.21 cat /share/proof
docker volume rm "$V"
```

Expect client-A. Stop on any error. Only remove the new disposable volume.

## AWS practical · storage, throughput, backup, network and EC2 costs possible

1. In [your lab VPC](AWS-VPC-CONSOLE-LAB.md) select two authorized Amazon Linux 2023 clients. Prefer different zones. Record each zone and attach a dedicated client security group. Confirm VPC DNS support and DNS hostnames are enabled. No public IP is needed for EFS.
2. Create efs-lab-sg allowing inbound TCP 2049 from the client group only. Allow client egress to efs-lab-sg on 2049. Leave unrelated rules alone.
3. EFS → Create file system → Customize. Use Regional, encryption at rest and the lab VPC. Review throughput and backup settings. In Network select one mount target per client zone with efs-lab-sg. Wait for Available and allow time for DNS. Keep the default lab access model without additional IAM enforcement for this isolated POSIX exercise.
4. Install amazon-efs-utils on both via an approved package source. Use the same filesystem ID on each. Start with an empty, unused mount directory. Stop if it is already mounted.

```bash
sudo dnf install -y amazon-efs-utils
read -rp 'Lab EFS file system ID: ' FS
sudo mkdir -p /mnt/efs-practice
sudo mount -t efs -o tls "$FS:/" /mnt/efs-practice
findmnt -M /mnt/efs-practice
```

Check the exact mount on both hosts before writing. The TLS helper may display a loopback address. Use the same ordinary numeric UID on both clients. On client A only, create a fresh directory on the disposable filesystem. Do not reuse an existing directory.

```bash
id -u
mountpoint -q /mnt/efs-practice &&
  sudo install -d -m 0750 -o "$(id -u)" -g "$(id -g)" /mnt/efs-practice/lab01 &&
  printf 'from-A\n' > /mnt/efs-practice/lab01/proof
```

On B, check the UID, read A's message and append a reply.

```bash
id -u
mountpoint -q /mnt/efs-practice &&
  cat /mnt/efs-practice/lab01/proof &&
  printf 'from-B\n' >> /mnt/efs-practice/lab01/proof
```

**Pass:** On A run `cat /mnt/efs-practice/lab01/proof`. Expect from-A followed by from-B. Reopen the file to avoid comparing an old buffer.

**Diagnose:** Timeout suggests TCP 2049, ACLs or mount target state. A DNS failure points to the VPC resolver or missing same-zone target. Permission denied after a successful mount suggests ownership, access point or IAM policy. Check `id` and `ls -ln` before changing permissions.

**Cleanup:** Leave the directory on both clients, then run `sudo umount /mnt/efs-practice` on each. If busy inspect open files. Verify both are unmounted. Delete only the disposable filesystem after checking its ID and contents, remove unused targets/groups and review backups and dedicated clients.

## Interview practice

1. **What protocol does EFS use?** NFSv4.
2. **What does EBS expose?** Block storage.
3. **What does a mount target provide?** A network endpoint inside a subnet.
4. **Which port?** TCP 2049.
5. **Why use Regional EFS?** To store data across multiple zones.
6. **Why use a local zone target?** To keep the mount path in the client zone.
7. **What protects data in transit?** TLS through the mount helper.
8. **What protects stored data?** Encryption at rest with KMS.
9. **What does POSIX ownership use?** Numeric UID and GID.
10. **What is an access point?** An application entry with a root path and optional enforced identity.
11. **Why check findmnt?** A failed mount can leave a writable local directory.
12. **What does a timeout suggest?** A network path or endpoint problem.
13. **What does EACCES suggest?** Access policy or filesystem permission failure.
14. **Does sharing prevent concurrent write conflicts?** Applications still need coordination.
15. **Does unmount delete files?** No, data remains on EFS.
16. **What is lifecycle management?** Moving eligible files between storage classes.
17. **What is throughput?** Bytes transferred per unit time.
18. **What is latency?** Time to complete an operation.
19. **Is replication a backup?** Independent recovery points are still needed.
20. **What proves the exercise?** A reads B's reply on the same file.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/efs/latest/ug/mounting-fs-mount-helper-ec2-linux.html) · [AWS guide 2](https://docs.aws.amazon.com/efs/latest/ug/network-access.html)

[Index](AWS-PRACTICAL-TRACK.md) · [Lab 2](AWS-CLOUDFRONT-PRACTICAL.md)
