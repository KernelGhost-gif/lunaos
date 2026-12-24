# LunaOS Boot and Execution Lifecycle

**Status:** Target lifecycle specification. The current Step 2 image is a bring-up root task, not this complete lifecycle.
**Architecture baseline:** [ARCHITECTURE_BASELINE.md](ARCHITECTURE_BASELINE.md)
**Component contracts:** [COMPONENT_BOUNDARIES.md](COMPONENT_BOUNDARIES.md)

---

## 1. Boot model and hardware ownership

LunaOS has one hardware-owning kernel in its initial architecture: seL4. Firmware and the authenticated bootloader execute before seL4; they do not run a second operating system beside it. seL4 owns the physical CPU privilege boundary, memory mapping, interrupt control and capability-mediated object access after handoff.

The first supported development target is the AArch64 QEMU ARM virt configuration proven in Step 2. The first physical hardware target is not yet selected. The QEMU machine is a simulation platform, and the Step 2 run did not validate physical firmware, IOMMU/SMMU isolation or a verified AArch64 configuration.

### Target boot topology

~~~mermaid
flowchart TD
  Reset["Power-on / reset"] --> ROM["SoC ROM and platform firmware"]
  ROM --> UEFI["UEFI Boot Manager + Secure Boot policy"]
  UEFI --> EFI["Authenticated Luna EFI loader"]
  EFI --> Verify["Verify signed boot manifest, kernel, root-task image and platform configuration"]
  Verify --> Measure["Optional TPM measurement and event log"]
  Measure --> Kernel["seL4 kernel takes hardware ownership"]
  Kernel --> Init["Initial root task / LunaCore bootstrap"]
  Init --> Services["Create service CSpaces, TCBs, VSpaces and endpoints"]
  Services --> Drivers["Start device-driver domains"]
  Services --> Storage["Start storage and filesystem domains"]
  Services --> Network["Start network and egress services"]
  Services --> Orbit["Start ORBIT supervisor and policy service"]
  Services --> Package["Start LunaPM verification and transaction services"]
  Services --> Console["Start console, login and TUI"]
  Console --> Ready["LunaOS service-ready state"]
~~~

The loader must authenticate the objects that it actually loads. UEFI Secure Boot authenticates EFI images according to firmware signature policy; it does not by itself authenticate every arbitrary raw ELF or payload that a later EFI loader reads from disk. The Luna loader therefore verifies a signed manifest that binds exact hashes, lengths, platform identifiers and version/rollback policy to the seL4 kernel and initial system bundle.

TPM measurement is an additional evidence channel. It does not replace signature verification or make an unauthorized image safe. If TPM 2.0 is absent or unsupported, boot policy must explicitly select a reduced assurance mode or refuse a security claim that depends on the measurement; it must not silently describe a non-measured boot as measured.

## 2. Boot phases

| Phase | Component | Required operation | Exit condition | Failure response |
|---|---|---|---|---|
| 0. Reset | SoC / firmware | Reset CPU, initialize trusted firmware and memory controller | Boot manager can execute | Platform recovery or halt |
| 1. Firmware policy | UEFI | Evaluate Secure Boot mode, enrolled keys and revocation policy | Authorized EFI loader is selected | Reject unauthorized EFI image; no unsigned fallback |
| 2. Loader initialization | Luna EFI loader | Establish console, locate signed manifest and trusted verification material | Manifest parse and platform match succeed | Enter authenticated recovery |
| 3. Image verification | Luna EFI loader | Verify kernel and initial system bundle signatures, hashes, lengths, version and platform ID | All images match authorized metadata and anti-rollback state | Reject image; preserve prior known-good slot if policy permits |
| 4. Measurement | Loader / TPM service | Extend measured boot events and retain event log where TPM available | Measurements recorded or explicit non-TPM policy selected | Apply the configured measured-boot policy; never claim measurements that were not made |
| 5. Kernel handoff | Loader | Load seL4 kernel, root-task image and device tree for the exact platform | Control transfers to the configured seL4 entry | Recovery or stop; no alternate kernel branch |
| 6. Kernel initialization | seL4 | Initialize kernel objects, memory map, interrupts, initial CSpace and root task | Kernel enters first user task | Fail-stop; loader recovery on next boot |
| 7. Bootstrap configuration | LunaCore initial root task | Verify platform/build manifest compatibility, enumerate initial caps, reserve pools and construct first service graph | Initial capability inventory and service plan pass checks | Stop before declaring system ready |
| 8. Core service start | Bootstrap / init supervisor | Start driver, storage, console, audit and ORBIT tasks with bounded capabilities | Each required service responds on expected endpoint | Do not start apps; enter degraded/recovery state |
| 9. Storage readiness | Storage manager | Mount or expose system/package stores, validate integrity and transaction journal | Required read-only system and package metadata available | Keep TUI in recovery mode; do not mount untrusted writable system state |
| 10. Network readiness | Network service | Initialize NIC, link and policy broker if supported | Network is either explicitly ready or explicitly unavailable | Keep all app network grants denied |
| 11. Package readiness | LunaPM | Load trusted repository root and cached package metadata; verify freshness | Package operations may be enabled | Allow read-only local recovery only; never install unverifiable packages |
| 12. ORBIT readiness | ORBIT supervisor | Validate policy engine, app object pools, broker endpoints and resource quotas | A dry-run app construction and denial test pass | No untrusted app launch |
| 13. User session | Login / console / TUI | Authenticate session; start unprivileged shell and diagnostics | User receives a functional serial/text session | Recovery shell with reduced operations |
| 14. Application launch | TUI → LunaPM/ORBIT | Verify package and manifest, authorize grants, construct task, provide scoped caps, start task | App reaches its declared entry point | Destroy partial objects and record failure |
| 15. Shutdown | Session manager / supervisor | Stop apps, flush storage, close grants, stop services in reverse dependency order | Filesystems and boot metadata are consistent | Record incomplete shutdown; recovery checks journal next boot |

### Service-ready predicate

The system is not ready merely because the kernel printed a boot line or the TUI is visible. The initial healthy-ready predicate must require:

- Kernel and boot image match the authorized platform manifest.
- Bootstrap has completed its capability delegation audit.
- Every service marked essential in the system manifest has replied to a versioned health request.
- Storage integrity and package-store state have been checked.
- ORBIT can deny a deliberately invalid launch and can construct a test task with only the expected capabilities.
- Audit event delivery is available or the configured degraded-mode policy is explicit.
- The console is operational.

Network availability is not an essential boot predicate on a device that supports offline operation. App network grants remain denied unless the network broker is healthy.

## 3. Bootstrap and capability handoff

seL4 gives the root task the initial capability space and boot-time objects, including untyped memory and device resources. That makes the root task a bootstrap authority, not an ordinary system manager. It must be treated as the highest-privilege user-space program.

The bootstrap shall construct a bounded service graph:

1. Read and validate the boot-time platform manifest. It includes the expected seL4 configuration identity, initial task hashes, device inventory, pool sizes, service image digests and IPC versions.
2. Create the minimum object pools for core services. Keep application pools separate from boot/device pools.
3. Create CSpaces and VSpaces for each service task and install only the capabilities required for that service.
4. Establish endpoint connections and health-report channels before releasing services.
5. Start device managers only after their MMIO/IRQ/DMA capabilities and platform mappings have been checked.
6. Start storage and network services above their driver interfaces.
7. Start the ORBIT supervisor with only its application object pool and narrowly scoped service endpoints.
8. Start LunaPM verifier/transaction, audit, console and login tasks.
9. Compare generated/observed capability inventories to the declared manifest. Any unexpected cap or unassigned device resource is a boot error.
10. Delete, revoke, return or permanently immobilize all bootstrap capabilities that are not required by the retained bootstrap function. The exact seL4 teardown mechanics must be proven in implementation tests.
11. Suspend or reduce the bootstrap to a small recovery function. It must not remain a universal privileged daemon.

~~~mermaid
sequenceDiagram
  participant K as seL4
  participant B as Bootstrap root task
  participant D as Driver manager
  participant O as ORBIT supervisor
  participant P as Policy evaluator
  participant S as Storage / network brokers
  participant A as App task

  K->>B: BootInfo + initial capabilities
  B->>B: Validate boot manifest and allocate pools
  B->>D: Delegate device frames, IRQ and bounded DMA pool
  B->>S: Delegate broker state and driver endpoints
  B->>P: Delegate read-only policy state and IPC endpoint
  B->>O: Delegate app object pool and approved service endpoints
  O->>P: Request policy decision for app manifest
  P-->>O: Decision + authorized endpoint list (not capabilities)
  O->>S: Request actual resource handles
  S-->>O: Scoped endpoint capabilities or denial
  O->>A: Create task; assign CSpace/VSpace/TCB and budgets
  O->>A: Delegate only approved endpoint capabilities
  A->>S: Use broker endpoint
  B->>B: Revoke unused boot authority and suspend
~~~

The policy evaluator cannot create the app or mint capabilities. It returns a constrained decision. ORBIT supervisor and each resource broker independently validate that the caller, package, user grant and endpoint request are consistent before exercising their own authority.

## 4. Application launch lifecycle

### Preconditions

- The application package is present in the verified package store.
- Its signed manifest binds publisher identity, package digest, app ID, ABI version, entry point, runtime requirements and requested capability names.
- The package has no unsupported permission or unresolved required dependency.
- ORBIT supervisor, policy evaluator, required brokers and audit service are healthy.
- Resource quotas are available.
- The current user/session is authorized to launch the app.

### Launch sequence

1. The TUI or other authorized client sends an AppLaunch request through a typed endpoint. The client does not pass a shell command or process ID to trust.
2. ORBIT verifies the client endpoint identity and obtains the package manifest and immutable digest from LunaPM or a trusted package service.
3. The policy evaluator validates the publisher, digest, ABI, user grants and requested permissions. Unknown or unsupported permissions cause denial.
4. ORBIT requests specific resource handles from storage, network, device, secret or session brokers. Brokers return only their own narrow endpoint capabilities.
5. ORBIT allocates the app’s TCB, CSpace, VSpace, memory pool, IPC endpoints and scheduling budget from the app pool.
6. The executable image is mapped read-only. Writable data is provided through app-specific storage handles. No host home directory or raw disk is mapped.
7. ORBIT installs only the capabilities listed in the launch result, audits the final CSpace map, and starts the task.
8. The application enters its declared entry point, communicates through versioned service IPC, and cannot gain extra capabilities merely by asking the TUI.
9. The task is observed for resource limits, crash, timeout and service liveness. ORBIT records lifecycle events.
10. On exit or fault, ORBIT stops the task, closes broker sessions, revokes broker-side access paths, reclaims owned objects and writes an audit result.

### Native isolation semantics

Native apps do not run under Linux syscall filters. A seL4 invocation is effective only if the task holds the relevant capability and the capability has sufficient rights. The application task should not receive authority to create arbitrary objects, map arbitrary physical memory, reconfigure scheduling globally or call device managers directly.

A language runtime or compatibility library cannot create authority by naming it. The loader converts an approved manifest declaration into concrete capabilities. A user grant is an input to that decision, not a direct kernel permission.

## 5. Package installation and update lifecycle

### App package

1. LunaPM obtains signed repository metadata and the target artifact.
2. It validates the trusted root chain, role thresholds, metadata freshness, version monotonicity, snapshot consistency, target length and digest.
3. The publisher key ID and package identity are checked against the authorized targets/delegation rules.
4. The artifact is unpacked into a staging namespace through a safe archive parser that rejects traversal, link escape, duplicate/path collision and malformed metadata.
5. Dependencies are resolved against immutable package identities and the target ABI.
6. The transaction service validates metadata and stages the completed package. It never runs an untrusted package-supplied shell hook with boot or system-store authority.
7. The transaction is atomically activated. If activation fails, the previous package record and payload remain active.
8. The audit service records publisher, digest, version, transaction and result.

### System update

System update changes the signed bootable system bundle and boot-state metadata; it is not a normal app install.

1. Verify update repository metadata and target bundle.
2. Download to an inactive slot or equivalent staging area.
3. Verify kernel, loader, root-task/system-composition manifest, service images, platform ID and exact hashes.
4. Perform offline integrity checks and, where practical, boot the staged slot in a test VM.
5. Mark the new slot pending with a bounded attempt counter.
6. On successful boot and health predicate, mark it good and advance the monotonic anti-rollback state.
7. On boot failure, enter the signed recovery path or return to a prior slot only if that version is still allowed by the anti-rollback policy.
8. Preserve a recovery bundle and a signed event record.

## 6. Shutdown, restart and recovery

### Normal shutdown

- Deny new app and package launches.
- Ask apps to stop within a bounded deadline, then terminate tasks that do not comply.
- Close network/device/file broker sessions and revoke broker-managed access paths.
- Flush filesystem transactions and storage metadata.
- Stop services in reverse dependency order: user sessions, ORBIT, LunaPM transaction, network, storage, drivers last.
- Write a shutdown audit record and update boot-attempt state only after storage is consistent.

### Service failure

- A driver failure marks its resource unavailable; dependent brokers fail closed.
- A storage failure denies file and package operations; do not expose a raw disk capability to applications as a fallback.
- A network broker failure denies new network access; existing sessions follow an explicit bounded-close policy.
- An ORBIT supervisor failure denies new app launches. Existing app authority is not expanded. Recovery restarts from the trusted service image and reconstructs only recorded, validated state.
- A policy evaluator failure means deny. No cached permissive decision may survive a policy version or publisher identity change.
- An audit service failure triggers the configured fail-closed/degraded policy. Security-sensitive operations may be blocked if audit integrity is a requirement for that class.

### Boot failure and recovery

A loader signature mismatch, kernel/configuration mismatch or anti-rollback failure must not fall back to an unsigned or lower-trust image. It enters an authenticated recovery environment or halts. Recovery can verify and install a new signed bundle, inspect logs, validate storage and restore service metadata. It does not expose unrestricted package scripts or application task creation.

### Optional Linux guest failure

If the optional Linux guest exists in a later release, the VMM pauses or destroys the guest and reclaims its assigned memory/virtual-device state. Host services remain independent. A guest crash must not cause the host to transfer more authority to the guest, nor launch a sibling kernel.

## 7. Optional Linux guest lifecycle

This path is explicitly not part of Step 3 implementation.

~~~mermaid
flowchart TD
  Host["Running seL4 / LunaCore host"] --> VMMStart["Start seL4-managed VMM task"]
  VMMStart --> Assign["Assign guest RAM, vCPU state and virtual-device endpoints"]
  Assign --> VerifyGuest["Verify signed guest kernel + rootfs bundle"]
  VerifyGuest --> GuestBoot["Boot Linux guest in VM"]
  GuestBoot --> GuestORBIT["Optional guest-local Linux ORBIT runtime"]
  GuestORBIT --> Desktop["Optional GNOME or KDE session"]
  GuestORBIT --> GuestApps["Guest Linux applications"]
  GuestApps --> Broker["Virtual storage / network / console services"]
  Broker --> Host
  GuestApps --> Crash{"Guest crash or policy stop?"}
  Crash -->|Yes| Destroy["Pause/destroy guest and reclaim its assigned resources"]
  Crash -->|No| GuestApps
~~~

Only a VMM owns guest control capabilities. The guest receives only virtual hardware. The guest kernel is trusted by guest applications but is outside the host TCB. It can see and modify everything presented to it as guest plaintext.

The official seL4 CAmkES VMM examples support the QEMU ARM virt machine and AArch64 Linux guest path. This is evidence that a future guest topology is technically viable, not evidence that LunaOS currently has one.

## 8. Step 2 evidence versus target lifecycle

### Observed in the successful Step 2 run

- Exact pinned AArch64 source/build inputs produced the seL4 17.0.0 kernel and existing root-task boot image.
- The root-task ELF was byte-identical across two clean builds: SHA-256 a39ec658e4885ca678a7ff2d7ed5785808cd5fbfabafa1e46ad1249440eeeb18.
- The combined image entered seL4 user space in QEMU ARM virt, found and initialized the supplied 16 MiB VirtIO block device, printed 32768 sectors and emitted exactly one LUNACORE_READY marker.
- The existing interactive serial TUI then appeared and remained active until the timeout stopped QEMU.
- The no-disk path withheld the marker and panicked at the expected VirtIO initialization check; the serial log then showed an unknown capability fault while handling the abort.

### Not demonstrated by Step 2

- Authenticated UEFI Secure Boot or Luna loader signature verification.
- Physical AArch64 hardware boot, measured boot, TPM use or key sealing.
- Capability partitioning among services or privilege reduction of the root task.
- ORBIT dynamic task creation, app memory/CSpace isolation or capability revocation.
- Storage filesystem, package repository, update, audit or recovery services.
- Linux guest, VMM, Linux ORBIT or GUI startup.

The Step 2 no-disk panic is an observed stop path, not graceful recovery. A future milestone should turn this into a bounded and auditable recovery transition.

## 9. Boot and runtime acceptance tests

| Test ID | Test | Expected result | Evidence |
|---|---|---|---|
| BOOT-001 | Verify manifest with valid signature | Loader continues | Signed image fixture, log and measured events |
| BOOT-002 | Modify one byte of kernel/root-task image | Loader rejects before handoff | Failure code and no seL4-ready marker |
| BOOT-003 | Roll back image version below policy | Boot/update rejected | Stored monotonic version and audit event |
| BOOT-004 | Unsupported platform ID | No device/service startup | Explicit unsupported-platform reason |
| BOOT-005 | Enumerate initial capabilities | Inventory matches generated manifest | Machine-readable boot capability report |
| BOOT-006 | Attempt to use an unassigned device capability | Kernel returns denied/fault | Negative capability invocation test |
| BOOT-007 | Start required service graph | All required health endpoints respond | Service readiness record |
| BOOT-008 | Kill policy evaluator | New app launch denied | Supervisor audit record |
| BOOT-009 | App A tries App B memory/endpoint | No access | Adversarial task test |
| BOOT-010 | App requests raw device/untyped capability | Denied | Capability map and negative IPC test |
| BOOT-011 | Storage/network broker crash | New requests fail closed | Failure-injection logs |
| BOOT-012 | Malformed package archive | Reject and clean staging | Artifact digest, staging state and audit |
| BOOT-013 | Power loss during package transaction | Previous or new package state is consistent | Reboot/recovery test matrix |
| BOOT-014 | TUI sends unauthorized policy edit | Denied; no capability mint | Audit record and unchanged policy state |
| BOOT-015 | Optional guest crash (future) | Guest destroyed; host services remain healthy | VMM log and host health result |

No test should be described as proving all seL4 security properties. Each test validates a specific lifecycle invariant.
