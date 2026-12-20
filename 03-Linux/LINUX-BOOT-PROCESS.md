# Linux Boot Process for DevOps Engineers

[Home](../README.md) · [Operating systems](OPERATING-SYSTEMS.md) · [Troubleshooting](#troubleshooting)

**What happens between pressing the power button and seeing a login prompt?** On a typical Rocky Linux or RHEL server, firmware selects a boot path. GRUB2 loads the kernel and an early filesystem into memory. Early userspace finds the real root filesystem. The system then starts the services needed for login.

## 1. Boot architecture

```mermaid
flowchart TD
    A[Power on] --> B[Firmware initializes hardware and runs POST]
    B --> C{Boot mode}
    C -->|Legacy BIOS| D[Boot code on selected disk]
    C -->|UEFI| E[EFI application on system partition]
    D --> F[GRUB2]
    E --> F
    F --> G[Kernel starts and unpacks initramfs]
    G --> H[Early userspace mounts real root]
    H --> I[Switch root and start host systemd]
    I --> J[Services and login]
```

This example follows a local disk boot with GRUB2. Network boot, direct EFI kernel boot and other boot loaders can take different paths.

## 2. BIOS, UEFI and POST

Firmware runs before Linux. During the power-on self-test (POST), it checks and initializes essential hardware such as memory and controllers. A server that stops here may have no Linux logs for this attempt. Check its console and hardware event log.

| Question | Legacy BIOS | UEFI |
|---|---|---|
| Full name | Basic Input/Output System | Unified Extensible Firmware Interface |
| How does disk boot begin? | Executes boot code from the disk's first sector | Loads an EFI executable, usually from a FAT EFI System Partition (ESP) |
| How is the choice stored? | Firmware device order | Usually BootOrder and Boot entries in nonvolatile memory |
| Typical disk layout | MBR, or GPT with a BIOS boot partition for GRUB | GPT with an ESP |
| Secure Boot | No UEFI Secure Boot | Can verify trusted EFI images when enabled |

MBR and GPT describe partition tables. BIOS and UEFI describe firmware interfaces. Seeing GPT alone does not prove the machine booted in UEFI mode.

```mermaid
flowchart TD
    A{Firmware path} -->|BIOS| B[MBR boot code]
    B --> C[GRUB core image]
    A -->|UEFI| D[EFI boot entry]
    D --> E[Signed shim on a typical Rocky system]
    E --> F[GRUB2 EFI executable]
    C --> G[GRUB menu]
    F --> G
```

**Check the current boot mode** on the host with sysfs mounted. A container or rescue environment may show a different view.

```bash
if [ -d /sys/firmware/efi ]; then echo UEFI; else echo 'EFI interface unavailable, usually legacy BIOS'; fi
lsblk -o NAME,SIZE,TYPE,PTTYPE,FSTYPE,MOUNTPOINTS
findmnt /boot/efi
```

On UEFI hosts with the tools installed, run these read-only checks.

```bash
sudo efibootmgr -v
mokutil --sb-state
```

Compare BootCurrent with BootOrder. The first describes the entry used this time. The second lists the normal selection order. Secure Boot is optional, so UEFI alone does not establish its status.

## 3. GRUB2 and kernel selection

GRUB stands for GRand Unified Bootloader. It can offer several installed kernels. On modern Rocky and RHEL installations, Boot Loader Specification entries commonly live under `/boot/loader/entries/`.

```mermaid
flowchart TD
    A[Default or manually selected entry] --> B[Kernel image]
    A --> C[Matching initramfs image]
    A --> D[Kernel arguments]
    B --> E[Transfer control to Linux]
    C --> E
    D --> E
```

```bash
uname -r
sudo grubby --default-kernel
sudo grubby --info=ALL
cat /proc/cmdline
```

Compare the running release from uname with the configured default. After a kernel update they can differ until reboot. Check the actual arguments used this boot in /proc/cmdline. The root= argument identifies the intended root filesystem. On LVM hosts, rd.lvm.lv= can request activation of specific logical volumes.

## 4. Kernel and initramfs

The kernel manages CPU scheduling, memory, devices and filesystems. It initializes built-in drivers and unpacks the initial RAM filesystem (initramfs). The kernel runs /init from that temporary environment as PID 1. On many systems this already uses systemd.

```mermaid
flowchart TD
    A[Kernel initializes memory and devices] --> B[Unpack initramfs into RAM]
    B --> C[Run early init]
    C --> D[Load required storage drivers]
    D --> E[Discover disks and partitions]
```

**Why use initramfs?** Imagine the root filesystem lives on an LVM volume. The tools to activate that volume may be stored inside it. Initramfs supplies the drivers and tools needed to reach it first. On Rocky Linux, dracut builds this image.

```mermaid
flowchart TD
    A[Discover storage] --> B[Assemble RAID or unlock encryption if needed]
    B --> C[Activate LVM if needed]
    C --> D{Root device available?}
    D -->|Yes| E[Mount real root at /sysroot]
    D -->|No| F[Wait for device or enter dracut shell]
    E --> G[Switch root]
```

Storage layers depend on the installation. This example shows encrypted storage below LVM. A plain partition can skip both steps.

```bash
sudo lsinitrd -m "/boot/initramfs-$(uname -r).img"
lsblk -f
sudo blkid
sudo lvs -o vg_name,lv_name,lv_attr,devices
findmnt -no SOURCE,FSTYPE,OPTIONS /
```

Use lsinitrd to inspect the modules in the running kernel's on-disk image. For a failed update, inspect the failed kernel's image separately. Compare actual volume names and UUIDs with the boot arguments.

## 5. systemd, targets and login

After switching root, the host systemd runs as PID 1. It starts units according to their dependencies. Independent jobs can run in parallel. A target groups units into a desired system state.

```mermaid
flowchart TD
    A[Host systemd PID 1] --> B[Local mounts and early initialization]
    B --> C[Basic system ready]
    C --> D[Console getty]
    C --> E[Network services]
    C --> F[SSH service if enabled]
    D --> G[Console login]
    E --> H[Remote login when reachable]
    F --> H
```

This shows functional relationships. Actual unit ordering varies. A console login can work while remote SSH is unavailable.

| Target | Purpose |
|---|---|
| rescue.target | Basic recovery environment with local filesystems where possible |
| emergency.target | Minimal shell with few dependencies, possibly a read-only root |
| multi-user.target | Typical server environment with text login |
| graphical.target | Multi-user environment plus graphical login |

```bash
ps -p 1 -o pid,comm,args
systemctl get-default
systemctl list-units --type=target --state=active
systemctl --failed
systemd-analyze time
systemd-analyze critical-chain
systemd-analyze blame | head -n 15
```

The default target is the configured goal. Active targets show what the system reached. A long duration in blame can overlap with other tasks. Check the critical chain and journal before deciding what delayed startup.

## Troubleshooting

Start with the last stage you can prove succeeded. Capture the first error on the console before changing anything.

```mermaid
flowchart TD
    A{Last visible stage} -->|No POST completion| B[Check hardware or VM console]
    A -->|No bootable device| C[Check disk visibility and firmware order]
    A -->|GRUB rescue| D[Check boot files and partition access]
    A -->|Kernel panic| E[Read panic and check kernel and root arguments]
    A -->|Dracut timeout| F[Check storage drivers and required volumes]
    A -->|Host emergency mode| G[Check failed mounts and units]
    A -->|Login works but SSH fails| H[Check sshd and network reachability]
```

| Symptom | First evidence to collect |
|---|---|
| Firmware cannot find a disk | Check whether the physical controller or VM sees the disk and whether the boot mode changed |
| GRUB menu appears but the selected kernel fails | Record the selected version and error. Compare its kernel and initramfs paths with a working entry |
| Dracut reports a missing device | Compare /proc/cmdline with blkid and lvs. Read /run/initramfs/rdsosreport.txt if available |
| A mount fails after switch-root | Compare /etc/fstab against lsblk -f and run findmnt --verify --verbose |
| Boot is slow | Match systemd-analyze critical-chain with journal timestamps |
| Console works but SSH fails | Check systemctl status sshd, ip -br address and ss -lnt |

### Worked example · A renamed swap volume

A server waits for an old swap volume after an LVM rename. The root volume still exists. A stale resume= or rd.lvm.lv= argument can cause an early wait. A stale /etc/fstab entry can cause a later failure. Identify where the old name appears before changing the boot configuration.

```bash
cat /proc/cmdline
sudo grubby --info=ALL | grep -E '^(kernel|args)='
sudo lvs -o vg_name,lv_name,lv_attr
swapon --show
grep -vE '^[[:space:]]*(#|$)' /etc/fstab
findmnt --verify --verbose
```

Compare three sources of evidence. What did the running kernel request? What will the next boot request? What volumes exist now? A missing swap device and a missing root device require different repairs. Preserve a known working boot entry and console access before planning any changes.

### Read the journal

```bash
journalctl --list-boots
journalctl -b -k --no-pager | head -n 60
journalctl -b -p warning --no-pager
journalctl -b -1 -p err --no-pager
journalctl -b -u sshd --no-pager
```

Use -b for the current boot and -b -1 for the previous recorded boot. Earlier logs require retained journal data. A failure before the journal starts may appear only on the console. Some commands require elevated privileges or packages absent from a rescue shell.

## Interview practice

**Explain Linux boot in 30 seconds.** Firmware checks the hardware and selects a boot device. In a typical Rocky Linux installation, GRUB2 loads the selected kernel and initramfs into memory. The kernel starts early userspace, which discovers storage and mounts the real root filesystem. After switching root, systemd starts the required mounts and services and brings up a login prompt.

**Does a GRUB menu prove Linux started?** No. It shows that the boot loader ran. Look for kernel messages to confirm the next stage.

**What does a dracut shell prove?** The kernel and early userspace started. Check which device or dependency prevented the transition to the real root.

**Can a system boot without GRUB2?** Yes. Firmware can load another boot loader or a suitable EFI kernel image directly.

**Practice task.** On a lab VM, identify the boot mode, running kernel, root device, PID 1 and default target. Then name one unit on the critical chain and use its journal to explain how long it took. The inspection commands above do not require a reboot.
