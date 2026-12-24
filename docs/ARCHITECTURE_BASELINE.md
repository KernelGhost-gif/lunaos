# LunaOS Architecture Baseline

**Status:** Proposed system baseline for review. This document defines the target architecture; it does not claim that the proposed services exist.
**Architecture branch:** phase3/system-architecture
**Evidence baseline:** LunaOS main at e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2; Step 1 audit commit b7024e9207cea8a39e90f020a6d4a9e982835d9da53e0e864ed19fd1375b5633; Step 2 validation run head 136c093ff5b4f357313346457f7f731f77771c4e73837c0bf48e370cecbb7492.
**Architecture decision:** LunaOS boots and owns the physical machine with seL4. ORBIT is a small, capability-governed user-space system of services above seL4. Linux is not a peer kernel; it is an optional future guest managed by an seL4 VMM.

---

## 1. Purpose and identity

LunaOS is a modular, security-first operating system whose primary application boundary is a separately protected seL4 task with explicitly delegated capabilities. It is not a Linux distribution with a different shell, and it is not a Linux desktop whose security depends on a collection of namespaces and prompts.

The target is a coherent system with five visible identities:

- **LunaCore** is the seL4-based machine foundation: kernel, trusted boot path, minimal initialization, and the capability policy that establishes the first services. The term must not be used as shorthand for every process in the complete operating system.
- **ORBIT** is the application execution and policy system. It consists of separated user-level services: a small supervisor with bounded authority, a policy decision component, and brokers for resources. ORBIT is not a new kernel and does not receive unrestricted access merely because it is called an enforcer.
- **LunaPM** is package, module, and system-update management. It verifies repository metadata and artifacts, manages dependencies and transactions, and asks ORBIT to create application tasks. It does not execute untrusted package scripts as root.
- **Tell** is the intended module language and ecosystem. It is not yet specified or implemented. Tell modules will cross process boundaries through a versioned capability/IPC contract, not by loading arbitrary extensions into a privileged service.
- **The user environment is TUI-first.** The first usable environment is a serial/text console, login/session service, shell, help, package operations, and diagnostics. Optional GNOME or KDE environments may later be delivered inside a Linux guest. A custom Qt desktop shell is not a foundation milestone.

This interpretation follows the latest explicit project-intent source, [LunaOS issue #1, “Slight change of direction”](https://github.com/KernelGhost-gif/lunaos/issues/1), while correcting its underspecified “separate kernel” boot description into a technically defined topology.

## 2. Architecture decision in one page

### Chosen topology

1. Platform firmware starts an authenticated bootloader.
2. The bootloader validates the LunaOS boot manifest and the seL4 kernel plus initial system image. A measured-boot event log may record each component where a TPM is present.
3. seL4 takes control of the physical machine. There is no separate bare-metal hypervisor underneath it in the baseline.
4. A small initial root task performs only boot-time allocation and capability delegation. Its initial authority is treated as highly privileged and temporary.
5. LunaCore establishes a set of isolated service tasks. ORBIT is one of these service families; it does not run inside the seL4 kernel.
6. Device drivers and storage/network services own only the MMIO, interrupt, DMA, and memory capabilities that they require.
7. ORBIT launches each untrusted application as a distinct seL4 task with its own CSpace, VSpace, TCB, memory budget, scheduling budget, and narrowly scoped IPC endpoints.
8. A TUI session talks to the same service APIs as other applications. The TUI is a client, not the policy authority.
9. A future Linux guest, if justified, runs as a VM under an seL4 VMM. It is not started as a sibling of seL4 by GRUB.

### Trust-zone view

~~~mermaid
flowchart TB
  subgraph Hardware["Hardware / platform trust"]
    FW["ROM / firmware / UEFI Secure Boot"]
    TPM["Optional TPM 2.0 measurements"]
    DMA["IOMMU / SMMU, where supported"]
  end

  subgraph Core["LunaCore: hardware-owning seL4"]
    Loader["Authenticated loader + image verifier"]
    Kernel["seL4 kernel"]
    Init["Minimal root task / bootstrap"]
  end

  subgraph Services["Isolated user-level services"]
    Drivers["Per-device driver tasks"]
    Storage["Storage + filesystem services"]
    Network["Network stack + network broker"]
    Orbit["ORBIT supervisor + policy + portals"]
    Pkg["LunaPM verifier + transaction service"]
    Console["Console, login, TUI services"]
    Audit["Audit / health / recovery services"]
  end

  subgraph Apps["Untrusted application tasks"]
    AppA["App A: own CSpace / VSpace"]
    AppB["App B: own CSpace / VSpace"]
    Tell["Tell module task"]
  end

  FW --> Loader
  TPM -. measured events .-> Loader
  Loader --> Kernel --> Init
  Init --> Drivers
  Init --> Storage
  Init --> Network
  Init --> Orbit
  Init --> Pkg
  Init --> Console
  Init --> Audit
  Orbit --> AppA
  Orbit --> AppB
  Orbit --> Tell
  AppA --> Storage
  AppB --> Network
  Apps -. capability-limited IPC .-> Services
  DMA -. platform isolation .-> Drivers
~~~

The diagram separates the kernel from user-space policy. seL4 mediates access to kernel objects and capabilities; ORBIT expresses application policy and arranges task construction. The service set is the system’s user-space operating environment, not a set of kernel extensions.

## 3. Why seL4 owns the hardware

The two-kernel diagram in Neonwave175/Orbit’s BootFlow.md shows GRUB branching into LunaCore/seL4 and Linux, followed by key release and coordination signals. It does not specify who owns physical memory, interrupt controllers, DMA, device registers, or processor privilege after GRUB. Two independent kernels cannot safely be assumed to own the same hardware concurrently.

seL4 already has a supported hypervisor mode on Arm AArch64. The official CAmkES VMM examples explicitly support QEMU ARM virt and boot Linux guests under an seL4-managed VMM. The technically coherent optional-guest topology is therefore seL4 at the hardware-owning level, with the VMM controlling a guest at the lower exception level. A third-party hypervisor underneath seL4 would become another privileged layer and enlarge the trust base without solving a demonstrated need.

The first LunaOS product should be seL4-native. A Linux guest is an optional compatibility environment, not a prerequisite for the core OS.

## 4. Kernel and service responsibilities

### seL4 kernel

The kernel provides the minimal mechanisms: address-space and memory-object control, threads and scheduling primitives, capabilities and CSpaces, endpoints/notifications, interrupts, and architecture-specific virtualization mechanisms. It is not expected to provide a POSIX process model, filesystem, networking stack, package manager, service manager, terminal or desktop.

The seL4 capability model is the authority boundary. A capability is an unforgeable reference with rights to a kernel object or resource. Possessing a capability, not presenting a string such as a username or an app name, is what authorizes a kernel operation.

### LunaCore bootstrap and system composition

The initial root task receives the initial capability space and memory/device inventory. The official seL4 documentation describes the root task as the most privileged user-space program and explains that it starts with capabilities for boot-time objects and memory. Consequently, the current monolithic root-task experiment is an acceptable bring-up vehicle but is not the desired steady-state authority model.

The bootstrap shall:

- Validate a boot-time system manifest and reject unsupported kernel/platform configurations.
- Allocate a bounded set of kernel objects and initial memory pools.
- Create the core service tasks and give each only the capabilities described by the system composition.
- Establish service endpoints and audit/health channels.
- Retain no general-purpose device or memory authority after handoff. The exact self-restriction and teardown sequence is a Step 4 design/test obligation.
- Enter a minimal maintenance state or suspend once the handoff is complete. It must not remain an unreviewed superuser process.

The initial service topology should be described declaratively and generated into a reproducible image. A CapDL-style capability description and a static component framework such as Microkit or CAmkES are candidates for the initial composition. The framework choice is deliberately left open until a prototype demonstrates the required dynamic ORBIT task-launch path; static core composition is a design requirement, not a decision that every application must be statically linked.

### ORBIT

ORBIT is a user-level subsystem with multiple privilege domains:

- **ORBIT supervisor:** the only component with authority to construct application tasks from a designated application object pool, set their scheduling budgets, and delegate selected endpoints. This supervisor is security-critical and part of the system TCB.
- **Policy evaluator:** parses and evaluates signed application manifests and user grants. It should be memory-safe, deterministic, bounded, and hold no device or global memory capability. A compromised evaluator must not directly mint capabilities.
- **Resource brokers:** storage, network, device, console, and secret services enforce the actual resource access. They receive a request through a typed endpoint and decide whether to provide a narrower capability or reject it.
- **Lifecycle/audit service:** tracks start, exit, resource use, revocation, and abnormal termination. It must not be able to expand an app’s authority.

ORBIT does not filter “Linux syscalls” in the seL4-native execution model. Native app authority is defined by CSpace capabilities and IPC interfaces. Linux seccomp/Landlock policy is relevant only inside a future Linux guest.

## 5. Major subsystem model

| Subsystem | Execution location | Primary responsibility | Authority and trust |
|---|---|---|---|
| Boot verifier / Luna loader | Pre-kernel boot stage | Authenticate kernel and initial system image | TCB; verify exact image digests and signatures |
| seL4 | Kernel, hardware-owning | Capabilities, address spaces, threads, scheduling, IPC, interrupts | Kernel TCB under the selected configuration |
| LunaCore bootstrap | Initial root task, then restricted | Construct initial service graph and delegate capabilities | Initially highly privileged; short-lived authority |
| ORBIT supervisor | Dedicated seL4 task | Create, constrain, stop, and account for app tasks | Narrow application object pool and scheduling authority |
| ORBIT policy evaluator | Dedicated task or library in an isolated policy process | Validate app manifests and requested rights | No device/global allocation authority |
| Storage/filesystem | Driver and service tasks | Block I/O, filesystem namespace, per-app data handles | Only assigned controller/MMIO/IRQ/DMA and storage caps |
| Networking | NIC driver, stack, and broker tasks | Link, IP, DNS, socket/session APIs and egress policy | No app receives raw NIC or host-global routing authority |
| LunaPM | Client plus privileged transaction service | Verify metadata, resolve dependencies, stage and activate packages | Verifier should be unprivileged; installer has scoped package-store write capability |
| Tell compiler | Build-time host tool initially | Compile source into a signed module artifact | Not on the runtime TCB; output must be verified |
| Tell module | Separate seL4 task | Implement a service or app module | Own CSpace/VSpace; typed IPC only |
| Console / TUI | Unprivileged session task | Login, shell, diagnostics and operator UI | No policy authority; sends requests through ORBIT/LunaPM APIs |
| Audit/health | Separate service task | Structured lifecycle records, health and recovery state | Append-only interface where possible; no app data by default |
| Optional Linux VMM | Dedicated seL4 task(s), future | Own VM control, guest RAM/interrupt/device models | TCB for the guest; no broad app-service authority |
| Linux guest | Guest kernel plus user space | Legacy applications and optional GNOME/KDE | Outside the seL4 kernel TCB; guest compromise exposes guest-visible data |

## 6. Application execution model

One application instance equals one seL4 task isolation domain by default. Separate instances receive separate object spaces and resource budgets; sharing is an explicit higher-level service, not an implicit shared UID.

An application launch request contains a package identity, immutable payload digest, ABI version, manifest, requested rights, resource budget, and session identity. The trusted launch path performs these operations in order:

1. Verify the package and manifest against an authorized publisher/repository trust chain.
2. Resolve requested permissions to explicit capabilities and broker endpoints. Unknown rights or unsupported ABI versions are denied.
3. Allocate a fresh TCB, CSpace, VSpace, memory pool, IPC endpoint set and scheduling budget from ORBIT’s designated pools.
4. Map only the application image, runtime libraries and declared read-only assets.
5. Create an app-private data namespace through the filesystem service. Do not map the host user’s entire home directory.
6. Give the app only the endpoints and object capabilities authorized by its manifest and current user grants.
7. Start the task only after construction, audit registration and resource quotas are complete.
8. On termination, revoke/delete endpoints, reap the task, reclaim its object pool, and record the result. A crashed broker must not create a path that widens authority.

Applications do not receive the initial BootInfo frame, root CNode, untyped memory, IRQ control, arbitrary MMIO, physical frame mappings, global scheduling control or boot-device keys.

## 7. Storage, networking, updates and recovery

### Storage

Storage is a user-level service graph: device driver → block/volume service → filesystem namespace server → capability handles exposed to ORBIT and applications. The initial QEMU VirtIO block path is a bring-up device, not a chosen production filesystem or hardware support matrix.

The system image should be immutable or verified at boot. Applications and users receive separate writable data areas through narrow handles. File descriptors are not the seL4 authority model; use capabilities to endpoints, notifications, memory objects, and service-specific object identifiers. A user-selected file can be exposed through an application-scoped file service handle.

The filesystem implementation, on-disk format, journaling, quotas, encryption design, and physical device matrix remain unresolved.

### Networking

A NIC driver receives only its device and interrupt capabilities and a bounded DMA pool. A user-level network stack and policy broker expose connection endpoints to ORBIT. No application gets a raw NIC, global interface configuration, arbitrary routing, or packet capture capability by default. Outbound access is denied by default and granted by service-mediated destination policy.

Physical DMA isolation must be designed per platform. seL4’s own caveats warn that DMA-capable devices can bypass software isolation when the platform’s DMA assumptions are not satisfied. Step 2 did not test IOMMU/SMMU enforcement.

### Updates and recovery

LunaPM manages package metadata and packages; the system updater manages bootable system bundles. These are related but distinct transactions. Package metadata follows TUF roles and freshness/rollback rules. A system update stages a signed, complete image into an inactive slot, validates it, activates it atomically, and keeps a known-good recovery image. A monotonic boot policy prevents an attacker from forcing a vulnerable older system image.

Recovery must work without trusting the damaged root filesystem: an authenticated recovery image, minimal service set, signed update source, serial/TUI repair interface, and clear path for restoring prior valid system state. Rollback is bounded by explicit security policy; “always boot an old slot” is not acceptable if it reintroduces a known-vulnerable image.

## 8. Optional Linux compatibility environment

Linux is not a sibling of seL4 and does not own the platform devices. If a compatibility desktop is justified, launch it as a VM under the seL4 VMM. The VMM receives specific capabilities for guest RAM, guest vCPU state and virtualized devices. It mediates guest faults, interrupts, timers and virtual-device access. Guest storage and networking should be virtual devices connected to narrow host services, not direct host device capabilities.

The Linux guest can run GNOME or KDE, existing Linux applications, and optionally the Linux-native KernelGhost-gif/orbit runtime for guest-local container workloads. That runtime remains inside the guest’s Linux kernel boundary. It is not the native seL4 ORBIT service and does not control LunaCore.

A compromised Linux guest may read and alter all plaintext and resources assigned to that guest. seL4 protects the host and other compartments from the guest only to the extent that the VMM, virtual devices, kernel configuration and hardware implementation are correct. Never describe the guest as protected from its own root/kernel compromise.

## 9. Execution and trust lifecycle

~~~mermaid
sequenceDiagram
  participant FW as Firmware / Secure Boot
  participant L as Luna loader
  participant K as seL4 kernel
  participant I as LunaCore bootstrap
  participant O as ORBIT supervisor
  participant P as LunaPM
  participant S as Storage / network brokers
  participant A as Application task
  participant T as TUI session

  FW->>L: Authenticate loader image
  L->>L: Verify kernel + signed system manifest
  L->>K: Load kernel and initial task image
  K->>I: Start root task with initial capabilities
  I->>I: Validate config; allocate service graph
  I->>O: Delegate bounded app pools and policy endpoint
  I->>P: Delegate package-store and repository endpoints
  I->>S: Delegate device-specific capabilities
  I->>I: Drop/revoke unused boot authority; suspend
  T->>P: Install package request
  P->>P: Verify metadata, signatures and target digest
  P->>O: Request launch with verified manifest
  O->>S: Request approved file/network/device handles
  S-->>O: Return scoped endpoint capabilities or deny
  O->>A: Create task and delegate approved capabilities
  A->>T: Use TUI/session IPC as an untrusted client
  A->>S: Request resource operations over scoped endpoints
  A-->>O: Exit / fault
  O->>O: Revoke endpoints, reclaim resources, audit
~~~

The lifecycle is intentionally independent of a Linux guest. If a guest is enabled later, it is started only after the seL4 core and host-side VM services are healthy. Guest failure must not require the host to expose new capabilities; the VMM destroys or pauses the guest and cleans up its assigned memory/device resources.

## 10. Security baseline and non-goals

The baseline relies on established mechanisms rather than new cryptographic constructions:

- UEFI Secure Boot authenticates UEFI images according to enrolled firmware signature databases. The next-stage Luna loader must independently verify seL4 and its initial system image; firmware Secure Boot does not automatically authenticate arbitrary later payloads.
- Measured boot records measurements into TPM PCRs where supported. Measurement is evidence about what booted, not a substitute for signature enforcement. A TPM-sealed secret must be released only under an explicit measured-state policy.
- TUF supplies repository metadata roles, key thresholds, target digests, freshness and rollback/freeze defenses. It is not the complete platform boot chain.
- seL4 capabilities are the native access-control mechanism. Broker prompts are UX, not enforcement.
- Standard, reviewed cryptographic libraries and algorithms are required. Do not create proprietary key exchange, encryption, signature, or MAC schemes.
- Firmware, kernel, VMM (if used), bootstrap authority, drivers with DMA access, and privileged brokers are part of the security review. The full system cannot be proven secure just because seL4 has verified configurations.

**Not in the first functional system:** remote attestation service, production Linux guest, key handoff to Linux, secure enclave/key vault, custom crypto, post-quantum transition, custom GUI, dynamic plugin loading into privileged processes, or a distributed ORBIT cluster.

## 11. Current state and evidence ledger

The classifications below are deliberately narrow.

### Implemented and verified

- Step 2 built the pinned seL4 17.0.0 kernel and AArch64 root-task image for QEMU ARM virt; the root-task ELF matched across two clean builds.
- The combined image booted under QEMU TCG, dropped to user space, initialized the supplied VirtIO block device, printed its 16 MiB capacity, emitted exactly one LUNACORE_READY marker, and reached the existing serial TUI.
- The negative no-disk QEMU test did not emit the marker and produced the expected VirtIO initialization error. The serial trace then showed a panic at the existing expect call followed by an unknown capability fault; this is a fail-stop test path, not graceful recovery.
- The pinned rust-sel4 world configuration set KernelVerificationBuild to off. The official QEMU ARM virt platform page labels the target as simulation-only and its proof status as N/A; QEMU boot success is not proof of seL4 security properties.
- The artifact's 17 files pass their uploaded SHA256SUMS checks.

This proves a successful boot and initialization milestone in that exact virtual environment. It does not prove verified seL4 security properties or the proposed service architecture.

### Implemented but not verified as a LunaOS system

- Neonwave175/Orbit has a monolithic seL4 Rust root task, VirtIO block driver integration, UART and a serial policy TUI. Step 2 compiled and booted that code; task isolation, capability delegation, runtime application launch and per-app enforcement are not present.
- Neonwave175/Orbit also has a separate Swift/C Linux namespace experiment. It is not a seL4 service and its default host-network setting is enabled.
- KernelGhost-gif/orbit has Linux OCI/container runtime and distributed control-plane code. Its own release-readiness document lists material gaps for hostile workloads and authenticated production use.
- LunaPM 0.9.5 can register Git-based recipes, clone sources and run shell build/install commands. It is an experimental developer tool, not a secure OS package manager.
- The old LunaOS Linux policy/security crates have tests, bounded proofs and Linux integration checks for their individual scopes. They are not part of the seL4 booted system.

### Designed but not implemented

- The seL4-native component graph and service APIs in this baseline.
- Capability-limited dynamic application task creation and resource brokers.
- Production signed boot, measured-boot policy, sealed data-key storage and recovery.
- Secure LunaPM repository metadata, atomic package transactions and system updates.
- Tell compiler, module format, ABI and runtime.
- Full TUI session system, storage filesystem, networking stack, audit service and physical hardware support.
- Optional seL4-managed Linux guest and GNOME/KDE environment.

### Unresolved

- First physical board and its verified seL4 configuration, DMA/IOMMU support and driver set.
- Exact boot firmware/loader chain and signing-key governance for each supported platform.
- Whether initial service composition uses Microkit, CAmkES, raw seL4 root-task construction, or a mixed approach.
- Dynamic application task lifecycle and capability-pool design under ORBIT.
- Filesystem and storage format, encryption model and per-user key protection.
- Tell language semantics and compiler/backend, module artifact and ABI versioning.
- LunaPM dependency solver and trust-root/role policies.
- License evidence for the Swift Satilite subtree and exact boundaries among the three project repositories.
- Whether an optional Linux guest is sufficiently valuable to justify the VMM/device-model TCB.

## 12. Source and reference baseline

## Source recovery limitations

The audit branch, Step 2 branch, issue #1, source trees, current documents, ADRs and Step 2 Actions artifacts were inspected directly at the revisions linked below. A targeted search of the available conversation and Library files did not locate the named WhatsApp export (“WhatsApp Chat with Bhuvan Suhith Friend”), a complete prior-chat archive, or the screenshot set referenced in earlier discussion. Issue #1 contains an image attachment, but that attachment was not independently retrieved and reviewed as an architecture source. No unverified chat paraphrase or screenshot interpretation is used as evidence here. The accessible written issue and repository code are the source of record for this baseline.

The current main README and earlier ARCHITECTURE, THREAT_MODEL and ORBIT_INTEGRATION documents still describe the previous Linux-first design. They are preserved as evidence and as useful Linux-guest compatibility material; they are not the authoritative statement of the new seL4-native target. Update the user-facing README only after this architecture baseline is reviewed.

The documented UEFI boot sequence is the intended reference model, not a claim that all future embedded boards use UEFI. Some ARM boards use a SoC ROM, trusted firmware, U-Boot or vendor-specific stages. The physical reference board must define the real authenticated boot chain, revocation and recovery policy before hardware security claims are made.

### LunaOS and project repositories

- [Step 1 forensic audit](https://github.com/KernelGhost-gif/lunaos/blob/b7024e9207cea8a39e90f020a6d4a9e982835d9da53e0e864ed19fd1375b5633/docs/FOUNDATION_AUDIT.md)
- [LunaOS intent issue #1](https://github.com/KernelGhost-gif/lunaos/issues/1)
- [LunaOS main source baseline](https://github.com/KernelGhost-gif/lunaos/tree/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2)
- [Step 2 source lock](https://github.com/KernelGhost-gif/lunaos/blob/phase2/lunacore-boot-validation/platform/lunacore/step2.lock.json)
- [Step 2 validation run](https://github.com/KernelGhost-gif/lunaos/actions/runs/51377624105)
- [Step 2 validation artifact](https://github.com/KernelGhost-gif/lunaos/actions/runs/51377624105/artifacts/17680154585)
- [Neonwave seL4/Swift ORBIT source](https://github.com/Neonwave175/Orbit/tree/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9)
- [Linux-native ORBIT source](https://github.com/KernelGhost-gif/orbit/tree/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc)
- [LunaPM source](https://github.com/Neonwave175/Luna/tree/645d120472e96fea1205bf3a5d190b5a62509952)
- [Existing LunaOS engineering decisions](https://github.com/KernelGhost-gif/lunaos/blob/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/docs/DECISIONS.md)
- [Existing Linux formal-verification scope](https://github.com/KernelGhost-gif/lunaos/blob/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/docs/FORMAL_VERIFICATION.md)

### Source files inspected at immutable revisions

**Neonwave175/Orbit — 4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9**
- [BootFlow.md](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/BootFlow.md) — intended but incomplete branch/boot narrative.
- [L4/Cargo.toml](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/Cargo.toml), [L4/toolchain/rust-toolchain.toml](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/toolchain/rust-toolchain.toml) and [L4/toolchain/targets/aarch64-sel4.json](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/toolchain/targets/aarch64-sel4.json) — dependency layout and target.
- [L4/src/main.rs](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/src/main.rs), [L4/src/read.rs](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/src/read.rs), [L4/src/policy.rs](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/src/policy.rs), [L4/src/tui.rs](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/src/tui.rs), [L4/src/aes256.rs](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/L4/src/aes256.rs) — root task, VirtIO, syscall bitmap, console and crypto experiment.
- [Satilite/src/parent.swift](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/Satilite/src/parent.swift) and [Satilite/Package.swift](https://github.com/Neonwave175/Orbit/blob/4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9/Satilite/Package.swift) — separate Swift/Linux experiment.

**KernelGhost-gif/orbit — 381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc**
- [docs/architecture.md](https://github.com/KernelGhost-gif/orbit/blob/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc/docs/architecture.md), [docs/threat-model.md](https://github.com/KernelGhost-gif/orbit/blob/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc/docs/threat-model.md), [docs/release-readiness.md](https://github.com/KernelGhost-gif/orbit/blob/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc/docs/release-readiness.md).
- [docs/adr/0001-single-threaded-reexec.md](https://github.com/KernelGhost-gif/orbit/blob/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc/docs/adr/0001-single-threaded-reexec.md) and [docs/adr/0002-fencing.md](https://github.com/KernelGhost-gif/orbit/blob/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc/docs/adr/0002-fencing.md).
- [crates/orbit-runtime](https://github.com/KernelGhost-gif/orbit/tree/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc/crates/orbit-runtime) and [crates/orbit-network](https://github.com/KernelGhost-gif/orbit/tree/381a3d4bea2bfe9ee80db089fb9a8a98b3fed0bc/crates/orbit-network).

**Neonwave175/Luna — 645d120472e96fea1205bf3a5d190b5a62509952**
- [pyproject.toml](https://github.com/Neonwave175/Luna/blob/645d120472e96fea1205bf3a5d190b5a62509952/pyproject.toml), [luna/package.py](https://github.com/Neonwave175/Luna/blob/645d120472e96fea1205bf3a5d190b5a62509952/luna/package.py), [luna/lunaapi.py](https://github.com/Neonwave175/Luna/blob/645d120472e96fea1205bf3a5d190b5a62509952/luna/lunaapi.py), [luna/cli.py](https://github.com/Neonwave175/Luna/blob/645d120472e96fea1205bf3a5d190b5a62509952/luna/cli.py).

**KernelGhost-gif/lunaos — main SHA e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2**
- [docs/DECISIONS.md](https://github.com/KernelGhost-gif/lunaos/blob/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/docs/DECISIONS.md) and [docs/FORMAL_VERIFICATION.md](https://github.com/KernelGhost-gif/lunaos/blob/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/docs/FORMAL_VERIFICATION.md).
- [crates/luna-policyc](https://github.com/KernelGhost-gif/lunaos/tree/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/crates/luna-policyc), [crates/luna-portald](https://github.com/KernelGhost-gif/lunaos/tree/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/crates/luna-portald), [crates/luna-egressd](https://github.com/KernelGhost-gif/lunaos/tree/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/crates/luna-egressd), [crates/luna-sys](https://github.com/KernelGhost-gif/lunaos/tree/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/crates/luna-sys), [crates/luna-launchd](https://github.com/KernelGhost-gif/lunaos/tree/e6866f8439e194cbebde27b9b32c8a898b1ec0a2540b00f9f3e65a8ff01e3ad2/crates/luna-launchd).

### External technical references

- [seL4 capabilities tutorial](https://docs.sel4.systems/Tutorials/capabilities.html)
- [seL4 root-task Rust tutorial](https://docs.sel4.systems/projects/rust/tutorial/root-task/)
- [seL4 untyped-memory tutorial](https://docs.sel4.systems/Tutorials/untyped.html)
- [seL4 verified configurations](https://docs.sel4.systems/projects/sel4/verified-configurations.html)
- [seL4 QEMU ARM virt platform](https://docs.sel4.systems/Hardware/qemu-arm-virt.html)
- [CAmkES component framework](https://docs.sel4.systems/projects/camkes/)
- [CAmkES VMM examples and supported QEMU ARM virt guest](https://docs.sel4.systems/projects/camkes-vm/)
- [seL4 caveats and DMA assumptions](https://github.com/seL4/seL4/blob/17.0.0/CAVEATS.md)
- [UEFI 2.10 Secure Boot image authentication](https://uefi.org/specs/UEFI/2.10/32_Secure_Boot_and_Driver_Signing.html)
- [TCG TPM 2.0 architecture and PCRs](https://trustedcomputinggroup.org/wp-content/uploads/Trusted-Platform-Module-2.0-Library-Part-1-Architecture_Version-185_pub.pdf)
- [NIST SP 800-193 Platform Firmware Resiliency](https://csrc.nist.gov/pubs/sp/800/193/final)
- [The Update Framework specification](https://theupdateframework.github.io/specification/latest/)
