# LunaOS text installer preview

This repository builds a **text-based, bootable x86-64 installer ISO**. The live environment uses Debian Live and starts a whiptail installer on the first console. The installer supports UEFI and legacy BIOS bootloaders, creates a GPT disk layout, and installs a Debian 13 (Trixie) base system with a LunaOS preview identity.

> **Project status:** this is an experimental installer preview, not a completed LunaOS distribution. The current LunaOS repository contains the security architecture, reference configuration, and early Rust services. It does not yet ship a custom kernel, integrated SELinux/Landlock/seccomp app runtime, signed verified-boot chain, dm-verity root, or A/B updater. The installed system is explicitly labelled as a Debian-based preview; no unimplemented security feature is enabled or claimed.

## Build

On a Debian 13 x86-64 build host with internet access (the workflow uses the Debian 13 `live-build` package):

```sh
sudo apt-get update
sudo apt-get install live-build debootstrap xorriso squashfs-tools grub-pc-bin grub-efi-amd64-bin mtools dosfstools
sudo ./installer/build-iso.sh
```

On Ubuntu 24.04, use a Debian 13 container for the ISO build because Ubuntu Noble ships an older `live-build` that lacks the plural `--bootloaders` option used for the BIOS+UEFI image. The GitHub Actions workflow performs this containerized build automatically.

The output is `dist/lunaos-installer-amd64.iso`, with a matching SHA-256 file. The build downloads Debian packages. Installing to a disk also requires internet access because the target Debian base is downloaded during installation.

## Install flow

Boot the ISO in UEFI or legacy BIOS mode. The whiptail flow asks for a target disk, hostname, username, and password, then requires a final destructive-operation confirmation. It refuses mounted disks, partitions instead of whole disks, and targets smaller than 16 GiB. The partition table includes a BIOS boot partition, an EFI System Partition, and an ext4 root partition.

The selected disk is fully erased. Back up data before testing. The installer never runs the destructive helper without an exact device-path confirmation token.

## Test

```sh
bash -n installer/bin/lunaos-installer
bash -n installer/lib/lunaos-install
bash -n installer/build-iso.sh
python3 installer/tests/validate-installer.py
python3 scripts/check_security_baseline.py
```

GitHub Actions builds the ISO, boots it in QEMU/OVMF against a disposable virtual disk, captures the actual live installer framebuffer, and publishes both ISO and screenshot artifacts.
