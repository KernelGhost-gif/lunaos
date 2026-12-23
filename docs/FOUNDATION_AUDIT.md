# LunaOS Foundation Audit
## Step 1 — forensic research, architecture reconciliation and repository baseline

**Audit date:** 23 December 2026 (Asia/Kolkata)  
**Primary repository:** [KernelGhost-gif/lunaos](https://github.com/KernelGhost-gif/lunaos)  
**Audited baseline:** `main` at `e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2`  
**Audit branch:** `phase1/foundation-audit`  
**Scope:** Read-only architecture and implementation audit. No runtime, installer, kernel, package manager, desktop or boot code changed. No pull request merged.

---

## Evidence standard and limitations

This report separates four kinds of evidence:

- **Source implementation:** code that exists at the audited commit.
- **Test evidence:** the exact tests or CI checks that ran, with their limits.
- **Project intent:** issues, design documents, READMEs and commit messages. These establish direction, not implementation.
- **Engineering recommendation:** an assessment in this audit. It is not a project decision until explicitly approved.

A feature is not considered implemented merely because a schema, plan, interface, policy compiler, test double or CI workflow exists. A kernel-enforced control requires a live target system, active configuration and a test that observes the expected enforcement.

### Conversation-history access limitation

The search available in this session covered indexed conversation and Library material for LunaOS, LunaCore, ORBIT, seL4, Luna/LunaPM, Tell, boot work, cryptography, SZH and BrainOS. It did **not** return the named export **“WhatsApp Chat with Bhuvan Suhith Friend”**, its full message history, or the screenshots/attachments from that export. Nor was a complete archive of all previous ChatGPT conversations available for direct inspection. Therefore this report does not claim to have searched that complete WhatsApp conversation or every previous chat.

The current conversation context contained useful project handoff notes, including the SZH/BrainOS QEMU work. These are treated as leads and cross-checked against accessible repositories. Where a recalled marker or earlier experiment could not be found in the accessible repository, it is labelled unverified rather than reproduced as fact.

### Repository snapshot

| Repository | Actual role observed | Evidence baseline |
|---|---|---|
| [KernelGhost-gif/lunaos](https://github.com/KernelGhost-gif/lunaos) | Linux-first security architecture, five Rust crates, policy/configuration and tests | `main`: `e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2` |
| [Neonwave175/Orbit](https://github.com/Neonwave175/Orbit) | seL4 root-task experiment plus a separate Swift Linux program in `Satilite/` | `main`: `4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9` |
| [KernelGhost-gif/orbit](https://github.com/KernelGhost-gif/orbit) | Linux-native Rust container runtime and distributed control-plane prototype | latest inspected commit: `381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc` |
| [Neonwave175/Luna](https://github.com/Neonwave175/Luna) | Python 0.9.5 source-recipe package builder with CLI and Tkinter GUI | latest inspected commit: `645d120472e96fea1205bf3a5d190b5a62509952` |
| [KernelGhost-gif/lunaos-desktop](https://github.com/KernelGhost-gif/lunaos-desktop) | Separate Qt 6/QML/C++ Wayland desktop and a copy of the old LunaOS core | latest inspected commit: `e3a684b7131db3f219b6e019c04f84c70cfea7814b1ecb7ccc9a0642f084f0d8` |
| [KernelGhost-gif/szh](https://github.com/KernelGhost-gif/szh) | Toybox/musl Linux distribution and userspace/kernel source archive | inspected tree; large repository/archive layout |
| [KernelGhost-gif/brainos-desktop](https://github.com/KernelGhost-gif/brainos-desktop) | Separate Linux/Qt desktop integration using the SZH/Toybox environment | latest inspected commit: `b67c52c1917284647bdb1d30fb73c47e0c07fbd2` |

The repositories use different Git object formats. LunaOS specifically uses **SHA-256 Git objects**. The other repositories must not be assumed to share that object format.

---

# 1. Executive findings

## 1.1 LunaOS identity

The most recent explicit architectural direction found is the 20 December 2026 issue [“Slight change of direction”](https://github.com/KernelGhost-gif/lunaos/issues/1). It describes a security-first, **TUI-first** system with three central pieces:

1. **LunaPM** — package and module management.
2. **ORBIT** — enforcement/management layer associated with seL4.
3. **LunaCore** — the production name for the seL4 component.

The issue says the seL4/LunaCore and ORBIT work can remain together in one repository for now, while Linux modifications stay in a separate repository. It also says modules are written in Tell and that GNOME or KDE should be considered for a GUI instead of prioritising the custom Qt shell.

That is the latest explicit high-level direction available. It has **not** yet been reconciled into the source tree, boot contract, repository boundaries or test pipeline. The old Linux-first architecture documents and five-crate workspace still exist. A newer intention is not the same thing as a migrated implementation.

## 1.2 Current implementation is not the intended new OS

At the audited LunaOS `main` commit:

- There is no integrated seL4 kernel or Linux kernel tree.
- There is no integrated bootloader/firmware trust chain.
- There is no bootable LunaOS image in `main`.
- There is no production LunaPM.
- There is no running ORBIT daemon or completed application launcher.
- There is no integrated Linux guest/VMM.
- There is no installed policy/portal service or verified permission UI.
- There is no completed Secure Boot, TPM-sealed key flow, immutable root, dm-verity or A/B updater.

There is meaningful engineering work in the pure Rust policy/security crates, Linux syscall wrapper, CI, fuzz targets and live Linux probes. That work should be retained as a source of validated algorithms, tests and Linux compatibility support. It should not be mistaken for a bootable operating system or directly transplanted into a different kernel boundary without interface review.

## 1.3 Biggest architectural risk

The largest blocker is not a missing feature. It is an **undefined machine topology**.

Issue #1 says ORBIT's enforcement layer runs on seL4 “managed by a bare metal hypervisor.” The associated [BootFlow.md](https://github.com/Neonwave175/Orbit/blob/main/BootFlow.md) then shows GRUB launching a LunaCore/seL4 branch and a Linux branch, with a key passed from one to the other.

The design does not say which component owns the physical machine, CPU privilege level, memory map, interrupt controllers, IOMMU, storage device, device models or VM lifecycle. It does not identify a VMM. It does not specify how two kernels share hardware. It does not define a key protocol.

seL4 is itself a microkernel that can run bare-metal and can act as a hypervisor for Linux guests through a VMM. If seL4 is the hardware-owning security kernel, the coherent topology is **UEFI/bootloader → seL4/LunaCore → seL4-managed Linux guest(s)**. If a different bare-metal hypervisor is placed underneath seL4 and Linux, that additional hypervisor becomes the machine's root of trust and is part of the trusted computing base. “Two sibling kernels launched by GRUB” is not a complete hardware isolation model. [Official seL4 documentation](https://docs.sel4.systems/projects/sel4/). 

## 1.4 Three different ORBIT implementations exist

The following must remain distinct:

- **Neonwave175/Orbit:** a Rust `no_std` seL4 root task under `L4/`, and a separate Swift/C-shim Linux program under `Satilite/`.
- **KernelGhost-gif/orbit:** a Rust 2024 Linux container runtime/orchestrator with namespaces, cgroups v2, OverlayFS, pivot_root, seccomp deny-listing, networking, Raft and gRPC.
- **The ORBIT role in LunaOS issue #1:** a proposed seL4-oriented enforcement authority. Its final protocol and relationship to the two implementations is not specified.

The shared name does not establish shared implementation, API, threat model or security boundary.

## 1.5 Immediate recommendations

1. Freeze one physical topology before building more subsystems.
2. Treat seL4/LunaCore as the recommended primary security kernel only if it owns hardware directly; use a named, reviewed seL4 VMM for Linux guests.
3. Treat the Rust Linux ORBIT as a guest-local compatibility/container runtime only if that extra Linux layer is actually needed. It is not the LunaCore enforcement boundary.
4. Keep the existing Linux Rust work and its ADRs; map each component to native seL4, Linux-guest compatibility or retired/archived work before porting.
5. Do not integrate the current `Neonwave175/Luna` shell-recipe mechanism as a privileged OS package manager.
6. Do not invent Tell's semantics. No compiler, grammar or module ABI was found.
7. Keep the custom Qt desktop paused as an architecture priority until the TUI and system trust model exist.
8. Make the next engineering step a small reproducible seL4 boot/bring-up validation, not another app, installer or desktop feature.

---

# 2. Historical discoveries

The available sources support the following chronology. “Implemented” means the repository contains the referenced code; it does not imply that the code is a production OS control.

| Date | Discovery / change | Evidence and status | Why it matters now |
|---|---|---|---|
| 16 Oct 2026 | Luna package manager reached an explicitly beta state and gained installer/CLI work. | [Luna history](https://github.com/Neonwave175/Luna/commits/main); experimental Python recipe runner. | Useful CLI and local development workflow, but not a trusted system package manager. |
| 14 Nov 2026 | BrainOS integration documented the SZH/Toybox terminal, runtime closure and boot requirements. | [BrainOS integration README](https://github.com/KernelGhost-gif/brainos-desktop/blob/main/kit/integration/README.md); documentation, test harnesses and later release workflow. | Demonstrates the distinction between a terminal embedded in a desktop and a real security boundary. |
| 16 Nov 2026 | BrainOS added kernel/initramfs/QEMU/ISO release pipeline and fixes for userspace library/runtime loading. | [BrainOS commits](https://github.com/KernelGhost-gif/brainos-desktop/commits/main). | Reusable build/reproducibility and QEMU validation techniques. Not LunaCore architecture evidence. |
| 4–8 Dec 2026 | Linux-native Rust ORBIT gained runtime/network/consensus/agent milestones. | [ORBIT commit history](https://github.com/KernelGhost-gif/orbit/commits/main), including OCI launch, bridge/veth networking, Raft and gRPC/agent changes. | Significant Linux-specific engineering exists, but the repo labels itself experimental and has explicit release blockers. |
| 2–6 Dec 2026 | Luna package-manager CLI and install/update code changed. | [Luna commits](https://github.com/Neonwave175/Luna/commits/main). | The tool remains a shell-recipe executor, not a signed package ecosystem. |
| 20 Dec 2026 | LunaOS's explicit direction changed toward seL4/LunaCore, a TUI-first base, Tell modules and separate Linux modifications. | [LunaOS issue #1](https://github.com/KernelGhost-gif/lunaos/issues/1), open, no discussion comments at audit time. | This supersedes older Linux-first *product direction* where contradictory, but does not erase useful Linux code or define the new topology. |
| 20 Dec 2026 | The seL4 ORBIT repository was being split/rearranged and recorded “works now” commits. | [Neonwave175/Orbit history](https://github.com/Neonwave175/Orbit/commits/main). | A recent experiment, not proof of integrated dual-kernel boot, production key management or Linux guest launch. |
| 21 Dec 2026 | The Qt/QML desktop was moved out of the pure LunaOS repository into `lunaos-desktop`. | [LunaOS commit history](https://github.com/KernelGhost-gif/lunaos/commits/main). | The repository boundary is cleaner, but the desktop repo retained a copy of the old core. |
| 22 Dec 2026 | A Debian 13 text-installer preview was proposed as open PR #2. | [PR #2](https://github.com/KernelGhost-gif/lunaos/pull/2), open and unmerged. | Useful bootstrap experiment, not an implementation of the seL4 design. |
| 22 Dec 2026 | The seL4 ORBIT repository had rename/move commits. | [Neonwave175/Orbit history](https://github.com/Neonwave175/Orbit/commits/main). | Current source layout is in flux; pin commits and build inputs before treating it as a stable dependency. |
| 23 Dec 2026 | The desktop repository continued work on Qt/QML resource packaging, runtime dependency fixes and ISO/QEMU startup. | [Desktop commits](https://github.com/KernelGhost-gif/lunaos-desktop/commits/main). | Implementation activity continued after the high-level TUI-first issue, but no later explicit architecture decision was found reversing issue #1. |

## 2.1 Historical SZH/BrainOS QEMU work

The user-provided history mentioned a marker named `SZH_INITRAMFS_READY`. That exact marker was not located in the accessible current SZH or BrainOS default-branch code. The current BrainOS pipeline uses different markers:

- `TOYBOX_CLI_READY`
- `WAYLAND_SOCKET_READY`

The marker name in the recalled earlier conversation therefore remains **unverified**. The reusable engineering principles are verifiable in BrainOS:

- Pin the exact SZH source commit used by a release.
- Set `SOURCE_DATE_EPOCH` and normalise cpio/gzip metadata.
- Sort archive entries and control inode ordering, timestamps, ownership and special device nodes.
- Rebuild twice after deliberately perturbing source file mtimes and compare the output SHA-256.
- Verify the resulting archive checksum.
- Boot the exact built kernel + initramfs in QEMU TCG.
- Capture serial logs, wait for a specific marker, assert command-level checks, and fail on early process exit or timeout.
- For a desktop path, require a stability interval, check logs for loader/sandbox failures, and capture a real framebuffer.
- Preserve build logs, kernel config, initramfs, checksums and screenshot as evidence.

Source references: [deterministic initramfs packer](https://github.com/KernelGhost-gif/brainos-desktop/blob/main/kit/integration/pack_initramfs.py), [reproducibility test](https://github.com/KernelGhost-gif/brainos-desktop/blob/main/tests/test_initramfs_reproducible.py), [QEMU smoke test](https://github.com/KernelGhost-gif/brainos-desktop/blob/main/scripts/qemu-smoke-test.sh), and [release workflow](https://github.com/KernelGhost-gif/brainos-desktop/blob/main/.github/workflows/release.yml).

**Adaptation:** create a deterministic seL4 boot artifact, pin the seL4 source/SDK/Rust toolchain, boot it in QEMU's supported seL4 platform, and assert a serial readiness marker plus expected capability/device initialisation. Do not copy the Linux initramfs pipeline mechanically: seL4 boot images and root-task packaging have a different contract. The same principles—pinned inputs, reproducible bytes, checksums, explicit boot markers, timeouts, failure evidence and retained artifacts—are reusable.

## 2.2 Previous conversations and screenshots

The complete named WhatsApp export and its attachments were not accessible. No engineering statement below is attributed to a particular Bhuvan message or screenshot unless the corresponding GitHub issue/repository source is available. The known issue is evidence for the direction, not a substitute for the missing conversation. A later project history recovery should import the full export and index screenshots before revisiting the unresolved design details.

---

# 3. Current repository audit

## 3.1 Actual LunaOS source tree

The inspected recursive `main` tree contains approximately 93 entries, grouped as follows:

```text
lunaos/
├── .github/workflows/
│   ├── formal-verification.yml
│   ├── fuzz-smoke.yml
│   ├── hostile-kernel-tests.yml
│   ├── nightly-fuzz.yml
│   ├── rust-quality.yml
│   └── security-baseline.yml
├── crates/
│   ├── luna-policyc/
│   ├── luna-portald/
│   ├── luna-egressd/
│   ├── luna-sys/
│   └── luna-launchd/
├── docs/
│   ├── ADVANCED_SECURITY_IDEAS.md
│   ├── ARCHITECTURE.md
│   ├── DECISIONS.md
│   ├── DESKTOP_UX.md
│   ├── FORMAL_VERIFICATION.md
│   ├── HARDWARE_AND_APPS.md
│   ├── ORBIT_INTEGRATION.md
│   ├── ROADMAP.md
│   ├── SECURITY_BASELINE.md
│   └── THREAT_MODEL.md
├── fuzz/
│   ├── corpus/
│   └── fuzz_targets/
├── scripts/
│   ├── check_security_baseline.py
│   └── luna-pkg
├── security/
│   ├── boot/
│   ├── kernel/
│   ├── policies/
│   └── sysctl/
├── tests/hostile-corpus/
├── Cargo.toml
├── Cargo.lock
├── README.md
└── SECURITY.md
```

No kernel source tree, seL4 source, bootloader source, VMM, root filesystem builder, signed release metadata, production package manager, integrated desktop, or bootable image exists in this `main` tree. The installer is proposed in PR #2 and is not part of `main`.

## 3.2 Workspace and build substrate

- Cargo workspace: five crates, Rust edition 2024.
- `Cargo.lock`: 85 packages at the inspected revision.
- Current cryptographic dependencies include Ed25519, SHA-2 and supporting crates. There is no ML-KEM, ML-DSA, SLH-DSA or Argon2 package in this lockfile.
- The current lockfile and repository use SHA-256 Git object format. CI must preserve it.

The five crate names ending in `d` do **not** mean five running system daemons: they are Rust library crates with library interfaces. There is no systemd service integration or production daemon binary for the portal, egress broker or launch service in this workspace.

## 3.3 Crate audit and status

| Crate | Observed implementation | Status | Main gap |
|---|---|---|---|
| `luna-policyc` | Pure Rust manifest/policy normalisation, architecture-specific seccomp BPF generation and interpreter, Landlock plan generation, cgroup profiles, SELinux CIL text generation, tier/attenuation checks and “why allowed/denied” explanations. | **Implemented and tested as pure policy logic.** | Policy outputs are not integrated into the proposed seL4 system. SELinux output is not evidence of a loaded/enforcing policy. |
| `luna-portald` | Capability grant state machine; app/instance/user/PID/process-start identity fields; one-time/session scope; expiry/revocation; constant-time token comparison; bounded IPC frame parser; policy-generation epoch. | **Partially implemented / model and library only.** | Not a running IPC broker; no authenticated service lifecycle or actual proxied resource channel. A state transition does not revoke a file descriptor already copied to another process. |
| `luna-egressd` | Pure exact-host, protocol and port policy validation; normalisation and IP classification helpers. | **Implemented and tested as pure logic.** | No integrated resolver, DNS pinning socket broker or privileged network daemon. |
| `luna-sys` | Linux-only syscall/FFI boundary: Landlock ABI query/apply, seccomp installation, cgroups v2, no_new_privs, capability drop, FD close-range, openat2-based descriptor opening, pidfd, SO_PEERCRED/SO_PEERPIDFD, SCM_RIGHTS, fs-verity measurement, KVM probe and namespace/mount functions. | **Implemented for selected Linux paths; live-tested on CI runner.** | Linux-specific; large unsafe surface and not a seL4 interface. Needs independent unsafe/ABI review and target-kernel integration before a release claim. |
| `luna-launchd` | Pure signature/manifest validation and launch-plan compilation; Ed25519 publisher identity; version/expiry checks; package digest/fs-verity checks; runtime trait abstractions; KVM configuration validation. | **Implemented as verifier/plan builder; runtime integration incomplete.** | `OrbitHardenedRuntime` returns unsupported because ORBIT lacks a pre-exec hook; direct Linux confinement is gated for CI; KVM type validates config/probes KVM but is not a completed supervisor and microVM production boot path. |

### Notable implementation details

**Policy compiler.** The pure crate models architecture mismatch, x32 rejection, kill-by-default, strict allow-list semantics and W+X/clone restrictions. This is stronger policy logic than the Linux-native Rust ORBIT's current seccomp deny-list. It should be retained, but Linux BPF policies and seL4 capability policies are different enforcement contracts.

**Portal.** The state machine binds authorisation to more than a PID. It records application identity, instance identity, uid, PID and process-start information. The newer Linux syscall wrapper adds kernel-pinned process identity through SO_PEERPIDFD. This is a valuable design principle but not portable as-is to seL4. The seL4 equivalent should be a capability endpoint and a trusted process identity managed by the supervisor, not a Linux PID copied into an API.

**Egress.** Exact host/port rules and pinned destination IPs are the right direction for a brokered Linux network path. The code is a policy layer, not the network service. The address-validation routine must remain consistent with current IANA special-purpose ranges and resolver behaviour.

**Syscall boundary.** `luna-sys` is the only current workspace crate permitted to use unsafe Rust. It wraps Linux-specific syscalls and kernel interfaces. Keep unsafe interactions narrow; do not assume the existence of a wrapper proves the syscall was invoked in the booted image.

**Launch verifier.** The signature format is currently Ed25519 over exact raw JSON bytes, followed by strict parsing with unknown fields rejected. The implementation has a TUF-inspired monotonic metadata-version check, but not a complete TUF implementation. Its KVM runtime has a configuration and input hash check, not the complete microVM process, jailer, virtio device, vsock, lifecycle and update supervision needed for a production microVM.

## 3.4 Tests, fuzzing and formal verification

The repository contains:

- Unit/property tests in the Rust crates.
- Kani harnesses for policy compiler and metadata/portal logic.
- Four libFuzzer targets: signed manifest envelope, policy compiler, portal IPC and egress filter.
- Four checked-in seed corpora.
- Seven hostile C fixtures under `tests/hostile-corpus/`.
- Live Linux tests under `crates/luna-sys/tests/`.
- Static policy consistency checking.

The exact verification limits are recorded in [FORMAL_VERIFICATION.md](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/FORMAL_VERIFICATION.md):

- Kani reasons about the production functions and bounded harnesses that are actually compiled. It does not prove the Linux kernel, boot chain, hypervisor, hardware, syscall ABI, device isolation or a running complete OS.
- Property tests sample inputs. They complement bounded proofs; they are not equivalent to exhaustive proof.
- Fuzzing explores reachable parser/policy paths under bounded runs and supplied corpus. It does not prove absence of all bugs or escapes.
- Live-kernel probes demonstrate the tested runner's actual Linux behaviour for a narrow set of controls. They do not establish a production configuration, full SELinux policy, namespaces/cgroup integration, an integrated boot image or hostile escape resistance.

The latest PR-head run demonstrates useful evidence for old Linux components. It is not evidence for the new seL4 direction.

## 3.5 CI results as of 23 December 2026

The exact PR head was `3215c58a2c71f14e2d6c49eacb62415df7ac5a96ca36bef6ec74be7dfe618a9d`.

| PR #2 check | Result | What that result means |
|---|---|---|
| Rust format, Clippy and tests | **Success** | Workspace code passed the configured quality/test gate. |
| Kani formal verification | **Success** | Configured bounded proof harnesses completed. |
| Live Landlock/seccomp/FD enforcement | **Success** | Configured Linux probes passed on the runner. |
| Fuzz smoke | **Success** | The short configured campaigns passed. |
| Static security baseline | **Success** | Reference config/schema consistency checks passed. |
| Installer ISO `build-test-boot` | **Failure** | The `Build hybrid installer ISO` step failed; the subsequent QEMU screenshot/boot step was skipped. |

The failure cause was not available in the job-step summary. It should not be guessed. The workflow therefore did **not** prove that the PR ISO successfully booted in QEMU.

A separate 23 December nightly deep-fuzz run against the then-current `main` SHA also failed in the “Run extended fuzz campaigns” step. The job summary does not identify the failing target or provide a verified cause in the inspected output. Treat this as an open failure to investigate, not proof of an exploitable bug and not a harmless flake.

Run references:
- [PR-head ISO job](https://github.com/KernelGhost-gif/lunaos/actions/runs/51202227703)
- [PR-head Kani job](https://github.com/KernelGhost-gif/lunaos/actions/runs/51202227731)
- [PR-head Rust quality job](https://github.com/KernelGhost-gif/lunaos/actions/runs/51202227607)
- [PR-head live-kernel job](https://github.com/KernelGhost-gif/lunaos/actions/runs/51202227660)
- [PR-head fuzz-smoke job](https://github.com/KernelGhost-gif/lunaos/actions/runs/51202227611)
- [23 December nightly fuzz failure](https://github.com/KernelGhost-gif/lunaos/actions/runs/51290442891)

The current `rust-quality.yml` also has `contents: write` and a workflow step that may commit formatting/lockfile changes back to `main` on a main-branch push. This is an intentional automation side effect in the current workflow, but should be reviewed as a repository governance policy. It is not part of this audit branch.

## 3.6 Security configuration and manifests

The following files are **reference inputs**, not a configured running kernel:

- `security/kernel/lunaos-security.config`
- `security/kernel/lunaos-drivers.config`
- `security/boot/kernel-command-line.txt`
- `security/sysctl/99-lunaos-hardening.conf`
- `security/policies/app-manifest.schema.json`
- `security/policies/signed-envelope.schema.json`

The Kconfig fragment requests SELinux, Landlock, Yama, lockdown, seccomp, kernel self-protection, forced module-signature verification and an LSM ordering. No selected kernel version or architecture has been pinned and no final merged `.config` or signed image is present. A config fragment is not an enabled LSM.

The manifest schema describes application identity, publisher key ID, package digest, sandbox tier, permissions, network access and resource limits. The schema itself does not authenticate publisher signatures. The verifier is separate. The signed-envelope schema is not a TUF metadata-role hierarchy.

---

# 4. Current versus intended architecture

## 4.1 Architecture currently described by LunaOS main

The old Linux-first documents and code imply this target:

```text
UEFI / GRUB
    |
    v
Upstream Linux kernel (intended; not integrated)
    |
    v
systemd (intended)
    |
    +---- SELinux policy (reference generation/config only)
    |
    +---- ORBIT Linux runtime
    |       namespaces + cgroups v2 + OverlayFS + pivot_root
    |       capability reduction + seccomp
    |
    +---- Luna launch policy
    |       signed manifest + publisher identity + package digest
    |       Landlock plan + seccomp BPF + cgroup profile
    |
    +---- Portal / egress broker (intended services)
    |
    +---- Optional Qt/QML Wayland shell in separate repository
```

This is a coherent Linux-first *design direction*, but it is not a currently bootable implementation. The current Rust workspace is mostly policy logic and Linux syscall wrappers.

## 4.2 Architecture proposed by issue #1 and Neonwave Orbit BootFlow.md

The written proposal is effectively:

```text
                         GRUB
                           |
                +----------+----------+
                |                     |
                v                     v
        LunaCore / seL4            Linux branch
                |                     |
                v                     v
             seL4                 wait for key
                |                     |
                v                     v
          decrypt disk            decrypt disk
                |                     |
                v                     v
            sign key               load kernel
                |                     |
                v                     v
             ORBIT                 ORBITED
                |                     |
                v                     v
          verify signs             systemd
                |                     |
                +------ release ------+
```

**This is a conceptual diagram from the repository, not an implemented boot flow.** The repository's `BootFlow.md` states that the Linux branch waits for a key, decrypts a disk and then loads the Linux kernel. It also says ORBIT and ORBITED are coordinated by signals from LunaCore. No protocol, code or boot integration for this sequence was found.

### Feasibility issues

1. **Two-kernel ownership is unspecified.** GRUB can load different payloads, but two independent kernels cannot both be assumed to own the same physical hardware without a hypervisor, partitioned hardware or a defined sequential handoff. The diagram shows neither.
2. **The proposed “bare metal hypervisor” is unnamed.** seL4 itself can act as a microkernel/hypervisor and host Linux VMs. If a separate hypervisor exists underneath, it—not seL4—is the physical root authority.
3. **The boot order is circular/unclear.** The Linux branch is shown decrypting storage before loading the Linux kernel. A bootloader/initramfs or VMM/storage broker must be specified to make this sequence possible.
4. **The key transfer is not a protocol.** “Sign Key” does not explain which key signs what, how the Linux side authenticates the sender, how confidentiality is provided, how freshness/replay is prevented, or what identity binds the release.
5. **“Verify Signs” is undefined.** The flow has no image measurement, signature format, manifest structure, boot policy, rollback state or failure behaviour.
6. **ORBITED is not located in source.** The name and interface have no accessible protocol/code specification.
7. **Failure semantics are absent.** There is no defined response to a missing device, bad signature, failed VMM, unavailable TPM, corrupt root filesystem, compromised Linux guest or a crashed broker.
8. **A guest kernel can access guest plaintext.** Once Linux has a usable decrypted root device, Linux kernel compromise gives the attacker the data exposed to that guest. seL4 can isolate the guest from other compartments; it cannot make a compromised guest kernel trustworthy with its own plaintext.

## 4.3 Recommended target architecture — recommendation, not approved decision

The most internally coherent interpretation of issue #1 is to make seL4 itself the hardware-owning kernel/hypervisor. Use Linux only as an explicitly supervised guest for compatibility. This avoids an unnamed third hypervisor and a parallel-kernel illusion.

```text
UEFI Secure Boot + measured boot (where supported)
                    |
                    v
          signed bootloader / image
                    |
                    v
       LunaCore = seL4 (hardware owner)
                    |
        +-----------+-------------------+
        |                               |
        v                               v
 seL4 root task / ORBIT            seL4 VMM
 policy authority,                 with explicit device model,
 capability brokers,              guest-memory/vCPU lifecycle
 boot/key policy                        |
        |                               v
        |                        signed Linux guest image
        |                               |
        |                        Linux guest kernel/initramfs
        |                               |
        |                        guest-local ORBITED (optional)
        |                               |
        |                        Linux applications / optional
        |                        GNOME or KDE guest session
        |
        +---- native seL4/TUI administration and services

LunaPM
  |
  +-- signed, versioned native modules for LunaCore/ORBIT
  +-- signed Linux guest packages only where required
  +-- explicit dependencies, rollback and repository trust
```

**Trust boundary:** the seL4 kernel and its boot chain, root-task policy services, VMM and device models, storage/key broker, and the code that verifies/loads their images are in the system TCB. The Linux guest is not trusted to protect LunaCore or other VMs; it is trusted only for the files and capabilities deliberately delegated to it. Apps inside one Linux guest still share that guest's Linux kernel unless individually isolated further.

This target is a recommendation based on feasibility and the stated goal. It does not establish that Bhuvan has explicitly approved seL4 as the direct hardware owner or selected a supported machine.

---

# 5. ORBIT and LunaCore analysis

## 5.1 Neonwave175/Orbit: seL4 project

The repository has two distinct areas:

- `L4/`: Rust 2024 `no_std`, `no_main` application using seL4 APIs.
- `Satilite/`: Swift 6.4 Linux executable with C syscall shims.

The `L4` package declares GPL-3.0-only, uses nightly `2026-10-28` and an AArch64 custom target. It refers to seL4 Rust crates through relative paths outside the repository (`../../rust-sel4/crates/...`). Those sources are not present in the inspected Orbit tree. A clean clone is therefore not self-contained unless the external checkout is arranged as an undocumented sibling dependency. No complete CI/build workflow was found in this tree.

### Actual seL4 root-task behaviour

The current root task:

- Uses `qemu-arm-virt` memory-map assumptions.
- Maps the PL011 UART at `0x09000000`.
- Maps VirtIO MMIO at `0x0a000000`.
- Allocates a DMA area and initialises a VirtIO block device.
- Reads and reports disk sector information.
- Enters an interactive serial TUI.
- Stores/looks up per-app policy records.

The TUI is a useful low-level bring-up experiment, but it is not yet a complete ORBIT enforcement service or system login.

### Serious security limitations in the current L4 code

- `main.rs` contains a literal placeholder 64-byte disk key generated as bytes 0 through 63, with a source comment explicitly saying real provisioning comes later.
- Policy records are 512-byte disk sectors: 32 bytes of SHA-256 binary identity plus a 480-byte bitmask of syscall numbers, encrypted with AES-XTS-256.
- The TUI allows an operator to enter an application name/hash and an arbitrary syscall allowlist.
- The code does not install a Linux seccomp filter. A syscall bitmap is not equivalent to the enforcement of a Linux syscall filter, and native seL4 components are governed by capability authority rather than the Linux syscall ABI.
- AES-XTS provides sector encryption/tweak handling but **does not authenticate** the policy record. An attacker able to modify the backing store may be able to tamper with ciphertext without an authenticity tag detecting it.
- The repository includes handwritten AES/SHA code. No evidence was found here of independent cryptographic review or full known-answer-test coverage. Do not use these implementations for production disk encryption, signatures, key derivation or secure boot.
- There is no verified Linux guest launch, disk unlock protocol, signed boot manifest, secure key provisioning or ORBITED coordination.

**Status:** experimental seL4 root-task and block-device/TUI bring-up; not a production kernel distribution and not the described two-branch enforcement system.

## 5.2 Neonwave175/Orbit: Satilite Swift/Linux component

`Satilite/Package.swift` defines a Swift executable called `orbit` plus C shims. The inspected parent/child flow:

- Creates a cgroup directory and writes memory, CPU and PID limits.
- Unshares mount, UTS, IPC and PID namespaces.
- Does not create a user namespace or perform UID/GID mapping.
- Sets `shareHostNetwork = true`, so the container shares the host network by default.
- Sets up a private mount tree, procfs and a new /dev tree, pivot_roots and then drops capabilities/no_new_privs.
- Executes the requested process.

This is a small Linux container experiment, not an seL4-to-Linux bridge, and not sufficient to claim strong application isolation. The code does not show a strict seccomp allowlist, Landlock, SELinux domain setup, a user namespace, or an isolated network namespace in the default configuration.

The issue text describes the Linux portion as GPLv2, but the accessible Swift Package manifest does not declare a license and no root LICENSE file was found in the Orbit repository tree. The L4 Cargo manifest does declare GPL-3.0-only. The exact license of all Orbit/Satilite components should be clarified with a proper LICENSE and per-component notices before reuse or distribution.

## 5.3 KernelGhost-gif/orbit: Linux-native Rust runtime

This is a substantially different project. It is a 13-crate Rust 2024 Linux container runtime and orchestration prototype.

Its verified/implemented vertical slices include:

- Linux USER/PID/mount/network/UTS/IPC namespace setup and UID/GID map logic.
- A single-threaded re-exec helper rather than running complex Rust child setup after fork from a multithreaded Tokio process.
- Parent/child READY/GO/ABORT-style setup handshake.
- cgroup v2 CPU, memory, swap and PID limits.
- Private mount propagation, OverlayFS setup, proc/sys handling and pivot_root.
- Capability reduction, descriptor close-range and an architecture-gated **seccomp deny-list baseline**.
- OCI image fetch, manifest/layer digest checking, staged extraction and path/symlink containment checks.
- Linux bridge/veth, service DNS and TCP/UDP forwarding.
- Persistent Raft, WAL/snapshot/fencing work, generated gRPC services and standalone node-agent leases.

The README and release-readiness document explicitly warn that this is not a Docker/Kubernetes replacement or production hostile-workload sandbox. Outstanding gaps include a strict seccomp allowlist, complete malicious-workload escape testing, mTLS/authentication, volume fencing, cross-node networking, actual workload rescheduling, live migration and several stress tests.

Its own release-readiness document is especially useful because it states what CI verifies and what it does not. A successful OCI launch, cgroup limit or Raft failover test is not an OS security certification.

## 5.4 Are both ORBIT projects required?

Not as two competing primary enforcement systems.

**Recommendation:**
- Give the seL4 project the canonical **LunaCore/ORBIT supervisor** role if seL4 is selected as the hardware-owning kernel.
- Keep Linux Rust ORBIT as a separate, optional Linux guest runtime if Linux guest applications need container compatibility and guest-local isolation. Rename the binary/role if necessary to prevent identity ambiguity.
- Do not merge the Swift Satilite prototype conceptually with the Rust ORBIT runtime. Decide whether it has any code worth retaining; it currently duplicates an incomplete Linux-container role.
- If a Linux guest has only trusted applications and no container use case, do not include a full container orchestrator just because it already exists.
- If a high-risk application requires a distinct kernel boundary, run a separately isolated VM or seL4 compartment. A container within the same Linux guest is not a second kernel.

## 5.5 VMM and trusted computing base

There are two coherent choices:

**A. seL4 is the bare-metal security kernel/hypervisor.** This is the recommended interpretation. It owns hardware resources and uses a defined seL4 VMM to host Linux. The VMM, guest device emulation, DMA/IOMMU configuration and storage broker are part of the TCB.

**B. A different bare-metal hypervisor owns the machine.** Then that hypervisor, its firmware/boot path, device emulation and management interface are part of the TCB. seL4 runs as a guest and cannot independently claim ultimate control over physical hardware it does not own.

Do not build both topologies implicitly. Choose one and document the TCB.

Official seL4 documentation describes seL4 as a microkernel with hypervisor support for Linux guests using a VMM; it also documents platform-specific support and verification scope. A proof of the kernel does not automatically prove all user-level VMM code, device emulation, IOMMU configuration or firmware. Sources: [seL4 documentation](https://docs.sel4.systems/), [seL4 virtualization documentation](https://docs.sel4.systems/projects/sel4/), [seL4 verified configurations](https://docs.sel4.systems/VerifiedConfigurations/).

## 5.6 Key handoff: proposed but not designed

No key handoff protocol was found. The documented flow does not define:

- What exactly is encrypted: entire disk, Linux guest root, user data, package store or only policy sectors.
- Whether seL4 decrypts blocks and exposes a virtual block device, or sends a raw encryption key into Linux.
- What exact image is authorised: kernel, initramfs, command line, root hash, guest configuration and VMM/device configuration.
- How measured boot is recorded and attested.
- How the guest authenticates the key broker, and how the broker authenticates the guest incarnation.
- Replay, freshness, rollback, VM identity and crash semantics.
- Whether the master key ever enters guest memory.
- Recovery when TPM, key broker, network or storage fails.

**Recommended security boundary:** keep the master storage key in the trusted LunaCore-side key/storage service. Where feasible, decrypt blocks behind a seL4-owned storage service and expose only a scoped virtual block device to the Linux guest. This still gives the guest plaintext for the data it legitimately accesses; it does not protect those bytes from a compromised guest kernel. Avoid transmitting a machine-wide master key into a guest unless the threat model explicitly accepts that guest as trusted.

The existing hardcoded key in the seL4 prototype must be removed before any key-management experiment. XTS alone is not an authenticated storage format.

## 5.7 Launch and supervision

A real launch protocol needs, at minimum:

1. Verify a signed package/module identity and immutable digest.
2. Resolve publisher authority through a trusted root/metadata hierarchy.
3. Evaluate the requested permissions against system policy.
4. Create the target compartment/VM and assign only the needed capabilities/devices.
5. Bind identity to the actual process or VM incarnation.
6. Give the application only broker endpoints, not ambient authority.
7. Enforce CPU, memory, PID and I/O quotas.
8. Record launch result and permission decisions.
9. Define crash, revoke, update and cleanup behaviour.

None of these steps should be delegated to the GUI. The TUI/GUI asks for user decisions; trusted services enforce them.

---

# 6. Security architecture

## 6.1 Trust boundaries

Recommended TCB for a seL4-bare-metal design:

- UEFI firmware and verified boot configuration.
- Signed bootloader and image-selection logic.
- seL4 kernel at the exact supported/verified build configuration.
- LunaCore root task and its capability distribution.
- ORBIT policy/broker/launch services.
- VMM and all privileged device emulation.
- Storage/key broker and cryptographic implementation.
- Any IOMMU/SMMU policy that protects DMA and device isolation.
- Trusted update and rollback enforcement components.

Outside the TCB, unless explicitly granted additional authority:

- Linux guest kernel and its userspace.
- Applications in a Linux guest.
- GNOME/KDE session and desktop shell.
- Application store and GUI.
- Download mirrors and untrusted package-build scripts.
- Third-party app developers.
- Telemetry and convenience services.

A component outside the TCB may still receive access to sensitive data by design. The point is to scope that authority, not claim the component cannot compromise its own data.

## 6.2 Secure boot and measured boot

Secure Boot is a chain of signature checks, not a one-time checkbox.

- UEFI Secure Boot validates EFI executables/drivers against firmware signature policy.
- The next bootloader stage must verify the signed kernel and all boot assets that affect execution.
- The initramfs, kernel command line, guest image, guest root hash, VMM config and module metadata must be cryptographically bound into the boot decision.
- Lockdown/module-signature policy must be active in any Linux guest expected to resist runtime kernel replacement.
- Firmware and bootloader settings must prevent unsigned alternate boot paths and untrusted command-line overrides.

TPM 2.0 measured boot extends the chain by recording measured components in PCRs and event logs. Measurement can support attestation or sealing a secret to a specific measured state. It does **not** itself prevent an altered image from booting. Secure Boot and measured boot have different purposes and should be combined where hardware supports them.

## 6.3 Disk integrity and encryption

- **dm-verity:** use for a read-only system image whose Merkle-tree root hash is authenticated by the signed boot metadata.
- **fs-verity:** use for per-file integrity of package/app content. A digest must itself be authenticated by a trusted manifest or signature. The kernel verifying the file against a supplied hash does not decide whether that hash is trusted.
- **Encryption:** protect user data and mutable state with a well-reviewed existing storage stack. Define separate system, user and app data keys where required.
- **Recovery:** key recovery and key rotation must be part of the design, not a post-release rescue script.
- **A/B updates:** update the inactive slot, authenticate it, boot it, require health confirmation, prevent rollback and retain a signed recovery path.

For the recommended seL4 topology, decide which component owns the encrypted block device and whose address space sees plaintext. Linux guest root should not receive unrelated host or user master keys.

## 6.4 Package/update chain

A JSON schema plus Ed25519 verification is not TUF. A full TUF-inspired update design needs roles and metadata for root, targets, snapshot and timestamp, with:

- Offline/threshold root keys.
- Delegated signing roles.
- Metadata expiration/freshness.
- Version monotonicity and rollback rejection.
- Snapshot consistency and target digest/length checks.
- Key rotation and revocation.
- Mirror compromise and freeze-attack resistance.
- Recovery and root-key compromise procedures.

Use TUF metadata for package and update trust. Package signatures and verified file digests remain tied to publisher identity and app manifest. Do not let a recipe execute arbitrary commands as root merely because its repository is trusted.

## 6.5 Application isolation

### Linux guest

The existing Linux techniques remain useful as *guest-local defence in depth*:

- SELinux enforcing domains for MAC.
- Landlock as an additional unprivileged restriction layer.
- Per-architecture seccomp allowlists with unknown calls and architecture mismatches denied.
- Namespaces and UID/GID maps.
- cgroup v2 limits.
- Private mount trees and minimal read-only roots.
- FD scrubbing and brokered resource access.
- Exact-host/port network mediation.

Landlock is an additive restriction mechanism, not a replacement for SELinux or the kernel boundary. Its ABI support is kernel-version-dependent; the current ADR ABI-5 floor should be preserved until a deliberate compatibility review. Do not advertise a new Landlock ABI number as an OS support guarantee.

### seL4 native workloads

A Linux seccomp program is not the seL4 app model. Native components should receive narrowly scoped capabilities/endpoints. Resource brokers hold the real resource and expose bounded protocols. For a revocable file, broker proxy operations rather than copying a raw persistent file descriptor and claiming it can be taken back.

### Containers versus microVMs

- A container uses the same kernel as its host. Namespaces and cgroups organise and limit processes, but they do not supply an independent kernel boundary.
- A KVM microVM uses a separate guest kernel and a VMM, reducing shared-kernel exposure at the cost of memory, startup time, device-model complexity and more TCB.
- If seL4 owns hardware and provides the VM boundary, Linux-guest isolation should be implemented through the selected seL4 VMM. The old `luna-launchd` KVM path assumes a Linux host with KVM; it is not a drop-in implementation on an seL4 bare-metal host.
- Keep the no-silent-downgrade rule. If the requested VM boundary is unavailable, fail launch. Do not silently start a weaker container.

Firecracker's design documentation is a useful reference for the VMM/device-model trust boundary, but it is a KVM VMM model, not an seL4 VMM and not automatically the right choice for LunaCore.

## 6.6 File descriptors and process identity

The existing ADRs identify real Linux security pitfalls:

- Closing an FD in the broker does not revoke a copy already transferred through SCM_RIGHTS.
- Use a brokered/proxied endpoint when immediate revocation is a requirement.
- Bind a grant to the application/package identity, process instance and peer identity.
- SO_PEERCRED alone gives PID/UID/GID but a PID can be reused; a pidfd-bound identity improves Linux process-incarnation binding.
- On seL4, model this with capabilities and authenticated endpoints rather than carrying Linux-specific PID semantics forward.

## 6.7 Login and post-quantum cryptography

“Quantum-safe login” is not one algorithm and does not mean replacing passwords with a single PQ primitive.

| Standard / primitive | Correct role | LunaOS use |
|---|---|---|
| ML-KEM (FIPS 203) | Post-quantum key encapsulation / key establishment. It is not a digital signature algorithm. | Establish session or transport keys for remote authentication/management channels, potentially hybridised during transition. |
| ML-DSA (FIPS 204) | Post-quantum digital signatures. | Sign boot metadata, package/update manifests and device/service identities where the entire verification chain supports it. |
| SLH-DSA (FIPS 205) | Stateless hash-based digital signatures, a distinct signature construction. | Alternative signature family for long-lived/backup trust roles where key/signature size and performance trade-offs are acceptable. |
| Argon2id (RFC 9106) | Memory-hard password hashing/password-based key derivation. It is not public-key cryptography or a PQ signature/KEM. | Store password verifiers and derive user-authentication material with unique salts and reviewed cost parameters. |

LunaOS's current launch verifier uses Ed25519, and the inspected lockfile contains no ML-KEM, ML-DSA, SLH-DSA or Argon2 dependency. No implemented quantum-resistant login system was found.

**Recommended staged policy:**

1. Define the identity and recovery model before implementing a login screen: local user authentication, device unlock, remote account access and package signing are distinct workflows.
2. Use Argon2id for password verifier storage; do not call it quantum-safe public-key cryptography.
3. Use standard, maintained libraries for NIST FIPS 203/204/205 primitives; do not write custom crypto.
4. Plan hybrid classical + PQ signatures/key establishment for boot, package/update signing and remote management until firmware, bootloader, VMM, OS crypto and tooling support the selected standards end-to-end.
5. Bind signatures to a format/version, key ID, purpose, validity and anti-rollback metadata. Rotate and revoke keys with an offline recovery plan.
6. Define whether a PQ migration must include UEFI Secure Boot/third-party firmware; if firmware only understands traditional algorithms, the measured/verified chain has a classical segment that must be documented.

Primary sources: [NIST FIPS 203 — ML-KEM](https://csrc.nist.gov/pubs/fips/203/final), [NIST FIPS 204 — ML-DSA](https://csrc.nist.gov/pubs/fips/204/final), [NIST FIPS 205 — SLH-DSA](https://csrc.nist.gov/pubs/fips/205/final), [RFC 9106 — Argon2](https://www.rfc-editor.org/rfc/rfc9106).

---

# 7. LunaPM and Tell

## 7.1 Existing Luna package manager

The accessible [Neonwave175/Luna](https://github.com/Neonwave175/Luna) source is Python 0.9.5. It has a CLI, a Tkinter GUI, JSON recipes and a small API.

A recipe contains a Git URL and optional configure/compile/install shell command strings. The implementation:

- Uses `git ls-remote` to observe the remote HEAD.
- Deletes/replaces the local checkout when the remote commit changes.
- Clones the repository.
- Runs recipe-provided commands through `subprocess.run(..., shell=True)` as the current user.
- Records a commit hash, but has no publisher signature or trusted repository metadata.
- Does not create a system package file manifest or reliable installed-file ownership database.
- Does not guarantee atomic install, upgrade or removal.
- Removes the clone and one expected executable on remove; arbitrary files installed elsewhere by a recipe require manual cleanup.

The README warns that recipes execute shell commands with the user's permissions and tells users to trust the repository.

**Status:** usable experimental developer tool; not a production OS package manager or security boundary.

## 7.2 Recommended LunaPM role

LunaPM should be a **CLI-first trusted package and module manager**, not a graphical app store. It should manage:

- Immutable package/module identity and version.
- Publisher key and repository trust.
- Signed metadata and digest verification.
- Dependency resolution and compatibility constraints.
- Staged, atomic installation/removal/update.
- File ownership and collision policy.
- Offline install and repository snapshots.
- Rollback/recovery and key rotation.
- Separate native seL4 modules and Linux guest packages.
- Build scripts as untrusted build inputs, sandboxed away from the privileged installer.

TUF should govern repository/update metadata; publisher signatures should cover package payloads/manifests. The package installer should not execute developer recipe shell text with system privilege. A build sandbox may run source recipes, but the resulting artifact must be independently identified, verified and installed as data with a known manifest.

## 7.3 Tell

The only direct evidence found is issue #1's statement that “modules will be written in Tell.” No Tell language repository, grammar, compiler, runtime, module ABI, type system, security model or packaging contract was found in the accessible LunaOS, Orbit, Luna or desktop repositories.

Therefore Tell's role is **UNRESOLVED**. Do not assume it is a module-description language, application language, policy DSL or system configuration language. Before LunaPM depends on Tell, obtain the actual specification, compiler/runtime and at least one working example. Decide whether Tell code executes as native seL4 components, compiles to bytecode, emits declarative metadata or targets something else. Until then, LunaPM can keep module metadata language-neutral.

---

# 8. Architecture decision matrix

Status definitions:
- **CONFIRMED:** directly supported by explicit current project direction or existing repository evidence.
- **RECOMMENDED:** best engineering recommendation in this audit, not yet approved.
- **UNRESOLVED:** contradictory or insufficient evidence.
- **SUPERSEDED:** an older direction is contradicted by a newer explicit decision.
- **REJECTED:** the examined approach should not be used for the stated security goal.

| # | Decision | Status | Evidence and alternatives | Reasoning, implications and consequences |
|---|---|---|---|---|
| 1 | Primary security kernel | **RECOMMENDED** | Issue #1 identifies seL4/LunaCore; old docs identify Linux. | Use seL4 as hardware owner if it is to be the root security boundary. Linux guest then cannot be allowed to control the host. Moderate/high integration complexity; wrong choice makes all trust boundaries and build work invalid. |
| 2 | Meaning of LunaCore | **CONFIRMED** | Issue #1 explicitly names seL4 as production LunaCore. | Name the production seL4 component LunaCore. The exact split between upstream seL4, root task, VMM and policy services remains unresolved. |
| 3 | seL4 topology | **UNRESOLVED** | Issue says “managed by a bare metal hypervisor”; seL4 itself can host VMs. | Must select direct bare-metal seL4 hypervisor vs another named hypervisor underneath. Extra hypervisor adds a major TCB and maintenance burden. |
| 4 | seL4 ORBIT | **RECOMMENDED** | Neonwave Orbit L4 root task exists; issue gives ORBIT enforcement role. | Define as the trusted policy/launch/broker service set built on seL4 capabilities. Do not treat the current policy TUI as complete enforcement. |
| 5 | Linux Rust ORBIT | **RECOMMENDED** | KernelGhost ORBIT is a real but experimental Linux runtime. | Keep only as guest-local container runtime if needed; not the system's primary enforcement boundary. Additional guest kernel/userland complexity, duplicated runtime policy and attack surface. |
| 6 | Swift Satilite | **UNRESOLVED** | Present in Neonwave Orbit; small namespaces/cgroup/pivot_root experiment, no user/net isolation by default. | Decide whether any source is worth porting or archive it as experiment. Avoid a third Linux runtime. |
| 7 | Linux's role | **RECOMMENDED** | Issue #1 separates Linux modifications; BootFlow suggests second branch. No guest protocol exists. | Treat Linux as a VM guest under seL4 for compatibility, not a sibling bare-metal kernel. Guest compatibility and desktop support cost memory/boot time. |
| 8 | Physical key handoff | **UNRESOLVED** | BootFlow only says “Sign Key” and “wait for key”; L4 currently uses a hardcoded test key. | Specify authenticated image measurement, freshness, VM identity, scoped storage device and recovery. Raw key handoff can expose host data to a compromised guest. |
| 9 | TCB | **RECOMMENDED** | Depends on hypervisor topology; seL4 proof coverage is configuration-specific. | Include boot chain, seL4, root task, VMM/device models, key broker, trust roots and IOMMU policy. Linux apps and UI stay outside, with explicit delegated data access. |
| 10 | TUI | **CONFIRMED** | Issue #1 calls LunaOS TUI-first/no stock GUI. | Base administration and recovery must work without graphics. Current serial policy TUI is only an experiment, not the final admin interface. |
| 11 | Optional GUI | **CONFIRMED / SUPERSEDES prior Qt-first work** | Issue #1 says GNOME/KDE if GUI; old desktop UX and Qt work remain in repo. | GUI is optional and unprivileged. Prefer existing desktop stack over prioritising a bespoke Qt shell. Exact session placement (Linux guest vs separate guest) unresolved. |
| 12 | Repository ownership | **PARTIALLY CONFIRMED; UNRESOLVED overall** | Issue #1 says LunaCore+ORBIT together for now, Linux modifications in another repo. | Preserve this immediate boundary. Exact canonical location for LunaPM, shared schemas and integration/build manifests is not settled. |
| 13 | LunaPM | **RECOMMENDED** | Luna repo is a shell-recipe prototype, not trusted OS package manager. | Build signed metadata, dependency resolution, atomic transactions and CLI-first modules. Do not privilege arbitrary recipe strings. |
| 14 | Tell's role | **UNRESOLVED** | Issue #1 only says modules in Tell. | Obtain grammar/compiler/runtime and module ABI before package/loader coupling. Guessing now can force a rewrite of module metadata and trust rules. |
| 15 | Package ecosystem | **UNRESOLVED** | Current repo has no actual ecosystem; Luna script builds Git repos; PR2 installs Debian Trixie. | Choose native module repository + optional Debian guest compatibility ecosystem, or another explicit system. Do not conflate dpkg/apt with signed LunaCore modules. |
| 16 | PQ cryptography | **RECOMMENDED** | No PQ primitives in current lockfile; NIST standards are final. | Use ML-KEM for key establishment, ML-DSA/SLH-DSA for signatures, Argon2id for password hashing. Hybrid migration and boot-chain support required. |
| 17 | First bootable release scope | **RECOMMENDED** | SeL4 root task only partially exists; Linux installer PR is a different bootstrap. | First prove a reproducible seL4 bring-up and a minimal trusted TUI. Do not require package manager, GUI, Linux guest or full key protocol for the first kernel boot milestone. |
| 18 | Existing Linux ADRs | **CONFIRMED as historical engineering decisions; applicability must be reclassified** | `docs/DECISIONS.md` ADR-001…010. | Retain safe policy logic, fail-closed, FD, path identity, egress and rollback lessons. Linux-specific implementation details do not automatically apply to seL4. |
| 19 | Debian installer PR #2 | **RECOMMENDED to remain unmerged pending direction** | Open PR; Debian 13 text installer, no LunaCore, no secure boot. | Useful temporary Linux bootstrap only if explicitly authorised. It does not advance the seL4 architecture and would make a misleading first distribution if presented as LunaOS release. |
| 20 | Parallel sibling bare-metal Linux + seL4 launch | **REJECTED as currently drawn** | BootFlow lacks a VMM/partition model or boot/key protocol. | A second kernel needs a defined hypervisor, hardware partition or sequential ownership model. The existing picture does not define one; implementing it as drawn risks an invalid security claim and a broken boot chain. |

### Decision detail and costs

**Kernel/topology.** Alternatives are Linux as host with seL4 guest, seL4 as host with Linux guest, or a third hypervisor owning both. Recommendation favours seL4 host because it best matches LunaCore's stated role. Performance cost comes from VM/device emulation and guest overhead; implementation complexity is high. Dependencies include supported CPU virtualisation, boot tooling, VMM, drivers and IOMMU policy. Getting this wrong invalidates the TCB.

**ORBIT split.** Alternatives are one supervisor with native services, guest-local Linux runtime, or two unrelated systems both called ORBIT. Recommendation separates security policy authority from guest compatibility. Performance overhead is small for broker calls but orchestration creates maintenance and duplicate policy risks. Getting this wrong lets Linux runtime status be mistaken for seL4 enforcement.

**Key handoff.** Alternatives are raw key pass-through, storage service exposed as a virtual device, or key derived/unsealed inside the guest. The safest default is a host-side key broker exposing a scoped device, subject to explicit performance and trust requirements. The key protocol is a high-complexity dependency with very high consequence if wrong. No design should be inferred from “Sign Key.”

**Desktop.** Alternatives are custom Qt, bundling GNOME/KDE, or no desktop initially. Issue #1 confirms optional desktop/TUI-first; exact desktop integration is not settled. A desktop guest can be resource-heavy. The main security principle is unchanged: shell is UI, not policy authority. A UI compromise should not grant resource capabilities.

**Packages/modules.** Alternatives are source recipes, signed binary artifacts, or declarative module manifests. Recommendation is signed immutable artifact/metadata with separate sandboxed build workflow. Atomic transactions and reliable ownership add complexity but avoid arbitrary install-script damage and partial rollback.

---

# 9. Engineering discoveries and reusable techniques

## 9.1 Preserve from LunaOS ADRs

These decisions are valuable and should not be casually weakened:

- **ADR-001 — pure Rust security logic:** keep policy normalization, BPF generation/interpreting, manifest verification and state transitions in safe Rust. Keep unsafe kernel/device interfaces in a narrow audited boundary. In the seL4 target, retain the pure logic where semantics remain portable and design new seL4 capability interfaces.
- **ADR-002 — strict architecture-specific seccomp allowlists:** if the Linux guest runs untrusted apps, keep fixed allowlists, architecture checks and fail-closed unknown syscall behaviour. The Linux Rust ORBIT's deny-list is not an equivalent substitute.
- **ADR-003 — Landlock ABI floor 5:** preserve the explicit fail-closed requirement for the Linux guest where Landlock is used. Reassess only with a compatibility matrix and new evidence.
- **ADR-004/008 — FD revocation:** a sender closing its descriptor does not revoke the receiver's duplicate. Use a mediated channel if immediate revocation matters. The seL4 analogue is a revocable capability/endpoint or a brokered protocol.
- **ADR-005 — egress controls:** exact hostname/protocol/port policy, pinned IP, reject ambiguous names and unsafe private/reserved answers. Keep resolution and connection in one authority to avoid DNS rebinding.
- **ADR-006 — no silent downgrade:** a VM request must not silently become a container/process sandbox. A missing VM backend means deny/fail.
- **ADR-007 — SHA-256 Git object format:** do not initialise a SHA-1 worktree and do not rewrite history to make checkout simpler.
- **ADR-009 — path identity and TOCTOU:** resolve beneath a trusted root with openat2 constraints and verify/use the same pinned descriptor. Do not check a path and later reopen an attacker-replaceable pathname.
- **ADR-010 — publisher and process identity:** bind publisher key ID to trusted identity and use kernel-authenticated process incarnation rather than a reusable PID. The seL4 approach should use capabilities and supervisor-tracked endpoint identity rather than Linux socket credential APIs.

These are not proof that all the associated mechanisms are integrated into a live OS. They are the project's existing design constraints.

## 9.2 SHA-256 Git CI workaround

The LunaOS workflows avoid `actions/checkout` because its default SHA-1 initialisation was incompatible with this repository's SHA-256 object format. The current working pattern is:

1. `git init --object-format=sha256`.
2. Add the remote.
3. Fetch the requested ref.
4. Checkout the exact event SHA detached.

Keep this in every future LunaOS workflow. Confirm the new branch and commit retain 64-character object IDs. Do not use `git clone`/checkout assumptions without testing against the repository's actual object format.

## 9.3 BrainOS/SZH build techniques worth reusing

- Pin external source commits instead of tracking moving default branches.
- Record toolchain and build inputs.
- Normalise archive metadata and use `SOURCE_DATE_EPOCH`.
- Use independent repeat-build hash comparison.
- Verify the archive structure, required files, device nodes and runtime loader closure.
- Boot the actual image in QEMU and wait for an explicit serial marker.
- Treat a timeout or early QEMU exit as failure.
- Verify command results inside the guest, not only that QEMU stayed alive.
- Save logs and screenshots as artifacts.
- Separate CLI boot proof from desktop proof.
- Keep screenshot checks as visual smoke checks only; they do not prove semantic correctness or security.

## 9.4 Linux ORBIT techniques worth reusing only for Linux guest

- Single-threaded re-exec helper; do not run child runtime setup in a multithreaded process after fork.
- Stop child execution until UID/GID maps and cgroup attachment are completed.
- Make mount propagation private before mounting the private root.
- Refuse host root as container root.
- Drop capabilities and inherited descriptors before workload exec.
- Separate policy logic from privileged syscalls.
- Test real packet exchange and actual cgroup values in disposable VMs.
- Use persistent WALs, checksums, sync barriers, monotonically increasing fencing tokens and crash-injection tests for distributed control-plane code.

The runtime's own status documentation should travel with the code. Do not reuse the verified vertical slices as a blanket security certification.

## 9.5 Installer PR techniques and gaps

Useful:
- Checks exact whole-disk type and refuses mounted disks/partitions.
- Requires an explicit destructive confirmation token tied to selected device path.
- Separate ISO build from target installation.
- Uses QEMU/OVMF and publishes a screenshot artifact.
- Explicitly labels the installed system as an experimental Debian base.

Gaps:
- The path string confirmation does not pin the physical disk identity across the checks and destructive operations. A robust future installer must bind the opened device to stable kernel identity and guard against hotplug/path substitution.
- The smoke script waits and captures a screenshot, but does not assert the expected installer text/state. Pixel entropy/non-dark tests can pass on the wrong screen.
- Static installer tests check source strings, not destructive-operation behaviour on real disposable virtual disks.
- The workflow's ISO build currently fails and does not reach the QEMU test.
- The target installer boot is not tested after installation; only live installer ISO startup was intended.

## 9.6 Reusable proof boundaries

For each control, record three independent layers:

1. A pure model/compiler test.
2. A live primitive enforcement test on the target kernel/hypervisor.
3. An integrated boot/runtime test using the actual released image.

The first does not imply the second; the second does not imply the third. This should become a shared acceptance-test convention across LunaCore, ORBIT and LunaPM.

---

# 10. Risks and blockers

| Priority | Risk | Severity | Why it blocks |
|---|---|---|---|
| P0 | Undefined hypervisor/kernel ownership and dual-boot topology | Critical | No secure boot, key handoff, device model or app isolation can be designed correctly until one topology is selected. |
| P0 | Placeholder hardcoded disk key and unauthenticated XTS policy records in seL4 experiment | Critical | Must never become production key handling; a writable policy sector has no authenticity protection. |
| P0 | Missing boot authorisation and key-handoff protocol | Critical | A signature label is not authenticated launch or safe decryption; compromised guest can access its plaintext. |
| P1 | No reproducible self-contained seL4 build dependency | High | External relative `rust-sel4` paths and nightly toolchain need pinning/reproducible CI. |
| P1 | No real integrated LunaCore/VMM/Linux guest launch | High | The central architecture exists as a sketch, not an end-to-end runnable system. |
| P1 | Identity/protocol boundary between the two ORBIT repos and ORBITED unresolved | High | Duplicated runtimes and inconsistent trust semantics will lead to integration debt and ambiguous security claims. |
| P1 | Existing Linux Rust ORBIT remains an experimental runtime | High | Its deny-list and documented escape/testing gaps preclude calling it the primary secure boundary. |
| P1 | LunaPM recipe execution is arbitrary shell at user privilege | High | Not suitable for privileged system updates, verified package installation or module lifecycle. |
| P1 | Tell specification absent | High | The package/module ABI and executable trust model cannot be finalised without knowing what Tell produces. |
| P1 | No signed verified boot / immutable system / rollback protections | High | No end-to-end trust from firmware to runtime. |
| P2 | Current LunaOS core is duplicated into the desktop repo | Medium | Two copies can drift and be mistaken for a single canonical integration; one owner/CI strategy is needed. |
| P2 | Desktop work continues despite newer TUI-first decision | Medium | Resources may be spent on a custom shell that is no longer the target priority. |
| P2 | Open PR #2 installer build fails before QEMU test | Medium | It is not a verified image; it also represents Debian Linux rather than the proposed seL4 foundation. |
| P2 | 23 Dec nightly fuzz failure has no identified cause in job summary | Medium | Must retrieve logs, failing target and reproducer before dismissing or treating it as a security bug. |
| P2 | Supported hardware/architecture matrix not selected | Medium | seL4 support, VMM availability, DMA protection and crypto support are platform-dependent. |

## 10.1 Blocker list that must remain visible

- Does seL4 own hardware directly?
- Is any other hypervisor intended? What is its name, version, role and TCB?
- Which exact CPU architecture and board are first supported?
- What is the canonical seL4 source/SDK commit and how is it fetched?
- Is Linux a guest? Which VMM boots it?
- What is ORBIT's process model on seL4 and what is ORBITED?
- What is the storage/key ownership model?
- What exact signed objects are verified before guest launch?
- What are the Tell grammar, toolchain and runtime ABI?
- Which repo is canonical for LunaCore, ORBIT, shared policy formats and LunaPM?
- Which crypto algorithms/signature formats are supported by the full firmware-to-package chain?
- Which earlier WhatsApp decisions/screenshots change or resolve any of these questions?

Do not hide these under a generic “future work” label.

---

# 11. Step 2 proposal

## Step 2 — minimal reproducible LunaCore boot-validation spike

**Purpose:** prove that the intended seL4 base can be built from pinned sources and reaches a deterministic serial readiness state in QEMU. This is the smallest useful engineering milestone because it tests the new project's actual foundation rather than expanding the old Linux architecture.

**Precondition:** maintainers explicitly approve the hardware ownership/topology and first target. A reasonable first *development target*, not yet a production hardware decision, is the AArch64 `qemu-arm-virt` platform already assumed by the current L4 code. If the intended device is x86_64 or a physical ARM board, the target must be selected and the VMM/platform plan revised before coding.

### Deliverables

1. A pinned seL4 source/SDK and Rust integration revision; remove undocumented sibling-directory assumptions or provide a reproducible source manifest.
2. A deterministic build recipe for the current minimal root task, toolchain and linker target.
3. A QEMU boot test for the exact built image, serial capture and explicit marker such as `LUNACORE_BOOT_OK`.
4. An initial boot report containing source/toolchain versions, image hash, QEMU command, serial log, timeout and exit status.
5. A documented list of hardware/capabilities initialised by the root task, plus fail-closed behaviour for unavailable required devices.
6. A clean distinction between actual seL4 boot success and the current policy-TUI/disk experiment.

### Acceptance tests

- Two clean builds from the same pinned inputs produce identical artifacts, or every nondeterministic input is identified and justified.
- CI fetches and builds the exact pinned seL4/Rust inputs without relying on a developer's sibling checkout.
- QEMU boots the artifact and serial output contains the expected marker within a fixed timeout.
- QEMU early exit, root-task panic or missing required device causes CI failure.
- The image checksum and boot log are retained as CI artifacts.
- No hardcoded key, test credential or unreviewed custom cryptographic path is used for boot authorisation.
- No Linux guest, key handoff, package installation or application sandbox is claimed by this milestone.

### Explicitly out of scope

- Do not implement the dual-kernel BootFlow as currently drawn.
- Do not implement disk decryption or key transfer.
- Do not add a Linux guest or ORBITED protocol.
- Do not port the five old Linux crates wholesale to seL4.
- Do not build LunaPM, Tell compiler/runtime or GUI.
- Do not merge the Debian installer PR.
- Do not introduce a custom cryptographic protocol.

### Why this is the right next slice

It creates evidence for a reproducible, booting security-kernel foundation while keeping the biggest design choices small and reviewable. After that succeeds, the next architecture contract can define root-task/ORBIT capabilities, the VMM/guest boundary and scoped storage. It does not pretend that a serial marker is a secure OS release.

---

# Appendix A — PR #2 installer review

[PR #2](https://github.com/KernelGhost-gif/lunaos/pull/2) is open and unmerged at the audit date. Head SHA: `3215c58a2c71f14e2d6c49eacb62415df7ac5a96ca36bef6ec74be7dfe618a9d`.

Eight changed files add a GitHub Actions workflow, installer UI and backend, installer README, static validation, QEMU smoke script and README changes.

The preview builds a Debian 13/Trixie amd64 hybrid ISO with a whiptail installer, a GPT partition layout, EFI System Partition and ext4 root. The backend downloads a Debian base via debootstrap and installs a Debian Linux kernel, systemd, GRUB, sudo and NetworkManager. It does not provide the proposed seL4/LunaCore boot design, a signed Secure Boot chain, disk encryption, dm-verity, immutable root, A/B update or application sandbox. The optional desktop path installs a LightDM/X11/Qt session, which is not the priority in issue #1.

The installer performs useful whole-device and mounted-filesystem checks, asks for confirmation and checks the selected device path against an environment token before erasing it. However, a path-string match is not a stable device identity pin; a future destructive installer must mitigate device hotplug and path substitution. The static test verifies source snippets and flags, not the behaviour of every destructive guard. The QEMU workflow boots the live ISO under OVMF and checks a screenshot for dimensions/visible pixels; it does not test the target installation through reboot. On the recorded PR head, the ISO build failed and QEMU was skipped.

**Audit decision:** do not merge this PR as the LunaOS distribution foundation. It can remain a temporary Debian bootstrap experiment if maintainers deliberately want that separate Linux milestone. Its UI/partitioning code should not silently become the installer contract for the seL4 target.

---

# Appendix B — External engineering references

These are primary references used to assess the relevant mechanisms. They are technical constraints, not proof that LunaOS implements them.

| Source | What it establishes | LunaOS impact |
|---|---|---|
| [seL4 documentation](https://docs.sel4.systems/) and [seL4 VMM/project documentation](https://docs.sel4.systems/projects/sel4/) | seL4 is a capability-based microkernel with hypervisor use cases; Linux guests require VMM functionality and platform-specific virtualisation support. | Resolve whether seL4 itself owns hardware and identify the actual VMM; don't invent sibling-kernel coordination. |
| [seL4 verified configurations](https://docs.sel4.systems/VerifiedConfigurations/) | Formal verification applies to particular kernel configurations/platform assumptions; not every driver, VMM, device model or full system component is thereby proven. | Define exact hardware/build configuration and TCB; avoid blanket “formally verified OS” claims. |
| [Linux Landlock documentation](https://docs.kernel.org/userspace-api/landlock.html) | Landlock is an additive restriction mechanism with ABI-specific features. | Retain Landlock for Linux guest hardening only with an explicit supported ABI matrix. |
| [Linux seccomp documentation](https://docs.kernel.org/userspace-api/seccomp_filter.html) | Seccomp filters restrict syscall exposure but are a process-kernel attack-surface reduction tool, not a separate kernel boundary. | Keep strict allowlists for Linux apps; do not describe them as equivalent to seL4 isolation. |
| [Linux dm-verity documentation](https://docs.kernel.org/admin-guide/device-mapper/verity.html) | dm-verity verifies read-only block contents against a trusted root hash. | Authenticate root hash in boot metadata and use an immutable base image. |
| [Linux fs-verity documentation](https://docs.kernel.org/filesystems/fsverity.html) | fs-verity verifies file contents against a Merkle tree and exposes a digest; the expected digest still needs external trust. | Bind measured package files to signed metadata. |
| [The Update Framework specification](https://theupdateframework.github.io/specification/latest/) and [security model](https://theupdateframework.io/security/) | Role-separated metadata and version/expiry checks defend against rollback, freeze and signing-key compromise classes. | Replace ad-hoc version checks with a complete trusted metadata architecture before package distribution. |
| [UEFI Secure Boot specification](https://uefi.org/specs/UEFI/2.10/) | Firmware applies signature policy to UEFI images and boot applications. | Complete the chain beyond the EFI executable to signed kernel/initramfs/command-line/root hash/guest configuration. |
| [TCG PC Client Platform Firmware Profile](https://trustedcomputinggroup.org/) | TPM measured boot uses PCR measurements and an event log; measurements can support attestation/sealing. | Use measured boot for state evidence and key policy; do not mistake it for prevention by itself. |
| [NIST FIPS 203](https://csrc.nist.gov/pubs/fips/203/final) | ML-KEM is a standardised post-quantum key-establishment mechanism. | Use for appropriate key establishment, not signatures. |
| [NIST FIPS 204](https://csrc.nist.gov/pubs/fips/204/final) | ML-DSA is a post-quantum digital signature standard. | Plan signature migration for boot/package/update identities where supported. |
| [NIST FIPS 205](https://csrc.nist.gov/pubs/fips/205/final) | SLH-DSA is a stateless hash-based digital signature standard. | Consider as a distinct signature family with larger signatures/performance costs. |
| [RFC 9106](https://www.rfc-editor.org/rfc/rfc9106) | Argon2id is a memory-hard password hashing/KDF construction. | Use for password verifiers/derivation, not as a public-key PQ primitive. |
| [Firecracker design](https://github.com/firecracker-microvm/firecracker/blob/main/docs/design.md) | KVM microVM isolation relies on a VMM and device-model/host boundary; those host-side components remain security-sensitive. | Use as a comparison for guest isolation and TCB accounting, not as a replacement for an seL4 VMM. |

### Compatibility/performance cautions

- seL4 VMM support, interrupt/device support and proof coverage vary by architecture/platform. An AArch64 QEMU prototype does not certify a desktop x86_64 release.
- A Linux guest has additional memory, storage and boot cost. A per-app VM multiplies this cost; use risk-based boundaries only where the threat model justifies them.
- A VMM and virtual device model add code to the TCB; minimise device surface.
- Landlock/SELinux/seccomp remain useful in a Linux guest, but their exact kernel ABI/config must be pinned.
- PQ signatures and KEMs have larger key/signature/message sizes and require end-to-end implementation support. Firmware and bootloader compatibility may be the slowest migration point.
- TPM availability, PCR profile, firmware implementation and recovery UX differ by device. Do not hardwire one desktop platform before choosing the hardware support matrix.

---

# Appendix C — Source references

### LunaOS source and decision records
- [LunaOS README](https://github.com/KernelGhost-gif/lunaos/blob/main/README.md)
- [Architecture](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/ARCHITECTURE.md)
- [Threat model](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/THREAT_MODEL.md)
- [Decisions ADR-001…010](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/DECISIONS.md)
- [Formal verification scope](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/FORMAL_VERIFICATION.md)
- [ORBIT integration](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/ORBIT_INTEGRATION.md)
- [Security baseline](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/SECURITY_BASELINE.md)
- [Advanced security ideas](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/ADVANCED_SECURITY_IDEAS.md)
- [Roadmap](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/ROADMAP.md)
- [Desktop UX](https://github.com/KernelGhost-gif/lunaos/blob/main/docs/DESKTOP_UX.md)
- [Issue #1: architecture direction](https://github.com/KernelGhost-gif/lunaos/issues/1)
- [PR #2: Debian 13 installer preview](https://github.com/KernelGhost-gif/lunaos/pull/2)

### Related project sources
- [Neonwave Orbit README](https://github.com/Neonwave175/Orbit/blob/main/README.md)
- [Neonwave Orbit BootFlow](https://github.com/Neonwave175/Orbit/blob/main/BootFlow.md)
- [Neonwave Orbit L4 root task](https://github.com/Neonwave175/Orbit/blob/main/L4/src/main.rs)
- [Neonwave Orbit policy storage](https://github.com/Neonwave175/Orbit/blob/main/L4/src/policy.rs)
- [Neonwave Orbit serial TUI](https://github.com/Neonwave175/Orbit/blob/main/L4/src/tui.rs)
- [Neonwave Orbit Swift parent](https://github.com/Neonwave175/Orbit/blob/main/Satilite/src/parent.swift)
- [Linux Rust ORBIT README](https://github.com/KernelGhost-gif/orbit/blob/main/README.md)
- [Linux Rust ORBIT architecture](https://github.com/KernelGhost-gif/orbit/blob/main/docs/architecture.md)
- [Linux Rust ORBIT release readiness](https://github.com/KernelGhost-gif/orbit/blob/main/docs/release-readiness.md)
- [Luna package manager](https://github.com/Neonwave175/Luna)
- [LunaOS Desktop](https://github.com/KernelGhost-gif/lunaos-desktop)
- [SZH](https://github.com/KernelGhost-gif/szh)
- [BrainOS Desktop](https://github.com/KernelGhost-gif/brainos-desktop)

---

## Audit conclusion

LunaOS has a substantive Linux security-policy prototype and several tested Linux primitives. The newest stated product direction is different: a TUI-first system whose security core is seL4/LunaCore and whose ORBIT role is tied to that kernel. The current codebase has not been reconciled to that direction.

The highest-value next work is therefore not a new desktop, installer or package-manager feature. It is to decide the physical topology, name the trusted kernel/VMM boundary, and demonstrate a pinned, reproducible seL4 boot. Only after that foundation is concrete should the project define the guest-launch/key protocol and allocate the existing Linux work to its correct layer.
