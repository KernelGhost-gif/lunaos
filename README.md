# LunaOS

**LunaOS is a security-first Linux desktop operating system project.** Its design goal is to make isolation, least privilege, verified software and understandable privacy controls the default, while delivering a polished, coherent desktop experience.

> **Project status: bootstrap / architecture stage.** A Debian Live text-installer preview can now be built from this repository, but it installs a Debian 13 base with LunaOS project branding—not a completed LunaOS operating system. There is still no custom kernel, integrated app confinement runtime, signed verified-boot chain, immutable root, or finished updater.

## Security objective

“Most secure OS” is an aspiration, not a verifiable security property. No operating system can guarantee safety against every kernel flaw, hardware defect, malicious firmware, compromised signing authority or undiscovered side channel. LunaOS will instead publish a precise threat model, enforce secure defaults, test each security boundary, disclose residual risks, and refuse to silently fall back to weaker isolation.

## Intended architecture

- **Linux kernel:** a maintained upstream kernel with a reviewed hardening configuration, minimal drivers, signed modules, kernel lockdown, SELinux in enforcing mode, Landlock and seccomp.
- **ORBIT:** one isolated runtime instance per application, using Linux user/PID/mount/network/IPC/UTS namespaces, cgroup v2 limits and a private filesystem. ORBIT is a separate project and is currently an experimental prototype; its own release-readiness documentation lists material gaps. LunaOS will not treat it as a hostile-workload security boundary until those gaps are closed and independently tested.
- **Layered app confinement:** SELinux domain separation, Landlock filesystem restrictions, a per-app seccomp allow-list, no ambient capabilities, a private network namespace by default, and explicit device/IPC access through brokers.
- **Verified boot and storage:** UEFI Secure Boot, measured boot where TPM 2.0 is available, signed boot artifacts, immutable system partitions protected by dm-verity, and fs-verity for supported independently updated executable files.
- **Trusted updates:** TUF-style metadata, offline threshold-protected root keys, signed artifacts, freshness and rollback checks, SBOMs, build provenance and reproducible-build verification.
- **Desktop:** a Wayland-first shell with explicit permission portals. Apps should never receive broad access to the user's home directory, global display, microphone, camera, clipboard or devices just because they were installed.

The boundaries are described in [the architecture](docs/ARCHITECTURE.md), [threat model](docs/THREAT_MODEL.md), [ORBIT integration plan](docs/ORBIT_INTEGRATION.md), [advanced security ideas](docs/ADVANCED_SECURITY_IDEAS.md), and [desktop UX direction](docs/DESKTOP_UX.md).

The Qt 6 / QML Wayland desktop shell lives in a separate repository: [KernelGhost-gif/lunaos-desktop](https://github.com/KernelGhost-gif/lunaos-desktop). This repository (`lunaos`) contains no QML or desktop shell code.

## Text installer preview

The `installer/` directory builds a bootable Debian Live x86-64 ISO with a whiptail text installer. It supports UEFI and legacy BIOS boot, a GPT disk layout, guarded whole-disk installation, and a Debian 13 base preview. Build and test instructions are in [installer/README.md](installer/README.md). The target installation downloads Debian packages and therefore requires a network connection.

```sh
sudo apt-get install live-build debootstrap xorriso squashfs-tools grub-pc-bin grub-efi-amd64-bin mtools dosfstools
sudo ./installer/build-iso.sh
```

The build uses Debian 13 `live-build` so it can include both GRUB 2 BIOS and UEFI boot paths. Ubuntu 24.04 users should use the Debian 13 containerized command documented in [installer/README.md](installer/README.md). The resulting `dist/lunaos-installer-amd64.iso` is an installer preview, not a production LunaOS release. Its limitations are disclosed in the live installer and installed system.

## Repository layout

| Path | Purpose | Status |
|---|---|---|
| `installer/` | Debian Live text installer ISO, disk installer and QEMU smoke test | Experimental preview |
| `security/kernel/` | Linux Kconfig hardening fragment | Initial fragment; target-kernel merge still required |
| `security/boot/` | Secure boot command-line policy | Reference input; not yet installed by a bootloader |
| `security/sysctl/` | Runtime kernel hardening defaults | Reference input; must be validated against target kernel |
| `security/policies/` | Default-deny application policy example | Specification only; no policy engine yet |
| `scripts/check_security_baseline.py` | Static policy consistency checks | Implemented |
| `.github/workflows/` | Baseline and installer image CI | Implemented |

## First checks

Requirements: Python 3.11 or newer.

```sh
python3 scripts/check_security_baseline.py
python3 installer/tests/validate-installer.py
```

The security baseline verifies that reference inputs remain internally consistent. It does **not** build a custom kernel, load SELinux policy, launch ORBIT, install Landlock/seccomp filters, test Secure Boot, or prove sandbox escape resistance. Installer CI builds the image and boots it in QEMU; see the installer workflow for the tested artifact.

## Security principles

1. **Default deny.** No app capabilities, host paths, devices or network access unless a narrowly scoped policy explicitly grants them.
2. **One app, one identity, one sandbox.** Do not share an app UID, writable root, network namespace or cgroup between unrelated applications.
3. **Kernel-enforced boundaries.** UI prompts are not security controls. The kernel and narrow brokers enforce the resulting permission.
4. **Monotonic confinement.** A running app may gain additional restrictions, not silently widen its authority. Broader permission changes require a new, reviewed launch.
5. **Fail closed.** Missing Landlock, SELinux, seccomp or required namespace support must block an untrusted app launch rather than downgrade it.
6. **Small privileged TCB.** The desktop shell and app UI never run as root. Privileged operations are exposed through a small, auditable broker with typed requests.
7. **Verifiable software.** Signed updates, rollback protection, build provenance, dependency review and an auditable vulnerability-response process are release requirements.
8. **Evidence over claims.** A passing unit test or CI build is not a security certification. Escape testing, fuzzing, hardware validation and independent review are required.

## License

Original LunaOS project files in this repository are licensed under **GPL-3.0-only**; see [LICENSE](LICENSE). This does not relicense Linux, ORBIT, firmware, third-party libraries, desktop components or packages. Each imported component retains its own copyright and license notices. Distributions must ship a complete per-component license inventory and corresponding source where required.
