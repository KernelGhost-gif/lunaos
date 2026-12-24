# LunaOS

**LunaOS is a security-first, TUI-first operating-system project built around seL4.** Its target design makes capability-based isolation and explicit resource authority the primary application boundary. A secure boot/update chain, production supervisor, package manager and user-facing services are still under development.

> **Current status:** the repository contains an evidence-backed architecture baseline, a reproducible AArch64 seL4/QEMU bring-up, and a growing set of prototypes. The successful Step 2 QEMU run validates a specific simulation configuration and initialization path; it does not prove the security of a complete LunaOS system or validate physical hardware.

## Target architecture

LunaOS has one hardware-owning kernel in its initial design: **seL4 / LunaCore**.

- **LunaCore** is the seL4 kernel platform and its minimal bootstrap. It owns the physical-machine boundary after handoff and creates isolated user-level service tasks.
- **ORBIT** is a family of user-space services above seL4: a narrow supervisor, policy evaluation, and resource brokers. It is not a second kernel and must not receive unrestricted authority simply because it is the enforcement layer.
- **LunaPM** is the planned package, module and system-update manager. It must verify repository metadata and artifacts and use transactional installation; it is not yet a production package manager.
- **Tell** is the intended module language. Its compiler, grammar, runtime and stable IPC ABI remain unspecified and unimplemented.
- **The first user environment is TUI-first.** Login, console, service diagnostics, package operations and permission workflows are intended to work without a desktop shell.

The target boot topology is:

`Firmware / UEFI → authenticated loader (planned) → seL4 / LunaCore → isolated native services and ORBIT`

Linux is **not** a peer kernel launched beside seL4 by GRUB. A Linux environment may be added later as an optional guest under an seL4-managed VMM, only if compatibility needs justify the additional trusted computing base. GNOME/KDE would belong inside that optional guest, not in the minimal host.

See [Architecture Baseline](docs/ARCHITECTURE_BASELINE.md), [Component Boundaries](docs/COMPONENT_BOUNDARIES.md), [Boot and Execution](docs/BOOT_AND_EXECUTION.md), [Architecture Decisions](docs/ARCHITECTURE_DECISIONS.md), and [Security Architecture](docs/SECURITY_ARCHITECTURE.md).

## Verified work and limitations

| Work | Evidence | What it does not establish |
|---|---|---|
| Foundation audit | [Foundation Audit](docs/FOUNDATION_AUDIT.md) | Does not mean all proposed features exist |
| Step 2 seL4 bring-up | [Step 2 validation contract](docs/LUNACORE_STEP2.md), CI run [51377624105](https://github.com/KernelGhost-gif/lunaos/actions/runs/51377624105) | QEMU simulation only; no physical-board or whole-system security proof |
| Step 4 capability-isolation prototype | [Bootstrap](docs/LUNACORE_BOOTSTRAP.md), [capability model](docs/CAPABILITY_MODEL.md), [isolation tests](docs/ISOLATION_TESTS.md) | Source is present; acceptance awaits the main-branch build/QEMU run and reproducibility evidence |
| Architecture baseline | The documents linked above | Target design, not an implemented service graph |
| Debian text installer preview | [Installer documentation](installer/README.md) | Installs a Debian 13 preview base with LunaOS branding; it is not the LunaCore/seL4 boot path |

The installer preview is maintained as an experimental convenience artifact. It does not install the planned seL4 kernel, ORBIT supervisor, LunaPM, Tell runtime, Secure Boot chain, immutable system image or production update system. Do not describe it as a security-hardened LunaOS release.

No current QEMU result establishes IOMMU/SMMU or DMA isolation, physical firmware behavior, production Secure Boot, TPM sealing, anti-rollback updates, or formal verification of the composed system. Those require separate implementations and evidence.

## Repository layout

| Path | Purpose |
|---|---|
| `docs/FOUNDATION_AUDIT.md` | Evidence-backed audit of existing repositories and implementation |
| `docs/ARCHITECTURE_BASELINE.md` | Chosen seL4-owned hardware topology |
| `docs/COMPONENT_BOUNDARIES.md` | Service, ORBIT and application authority boundaries |
| `docs/BOOT_AND_EXECUTION.md` | Target boot and service lifecycle |
| `docs/ARCHITECTURE_DECISIONS.md` | Explicit architecture decisions and rejected alternatives |
| `docs/SECURITY_ARCHITECTURE.md` | Boot, storage, update, DMA and application security model |
| `docs/ROADMAP.md` | Ordered implementation phases and exit criteria |
| `platform/lunacore/` | Pinned seL4 bring-up and validation inputs, including the separate Step 4 prototype |
| `security/` | Earlier Linux hardening reference inputs; not the native seL4 enforcement layer |
| `installer/` | Experimental Debian-based installer preview |

The original Linux-specific ADRs and hardening examples remain as historical and optional Linux-guest reference material. They are not substitutes for native seL4 capability enforcement.

## First check

Requirements: Python 3.11 or newer.

```sh
python3 scripts/check_security_baseline.py
```

This runs static consistency checks against the checked-in Linux hardening reference inputs. It does not build or boot the seL4 kernel, run ORBIT, enforce capabilities, install SELinux/Landlock/seccomp, test Secure Boot, or prove sandbox isolation.

## Security principles

1. **Default deny:** applications receive only capabilities explicitly required for their service contract.
2. **Separate tasks:** untrusted applications run in independent CSpaces, VSpaces and TCBs.
3. **Kernel-enforced authority:** interface prompts are not security controls; seL4 capabilities and narrow brokers enforce access.
4. **Bounded resources:** object pools, memory, scheduling and device access have explicit limits.
5. **Fail closed:** failed authorization, object construction or service health must not silently widen privilege.
6. **Small privileged TCB:** the bootstrap and supervisor remain narrow, auditable and subject to authority-reduction work.
7. **Evidence over claims:** a green build or QEMU screenshot is not a security certification. Hardware validation, adversarial tests and independent review remain required.

## License

Original LunaOS project files in this repository are licensed under **GPL-3.0-only**; see [LICENSE](LICENSE). Imported components retain their own copyright and license notices.
