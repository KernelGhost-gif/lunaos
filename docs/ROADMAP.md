# LunaOS Implementation Roadmap

**Status:** Architecture-aligned implementation plan. This replaces the old Linux-first stage ordering. It does not claim that any planned component is already implemented.
**Architecture contract:** [ARCHITECTURE_BASELINE.md](ARCHITECTURE_BASELINE.md)
**Boundaries:** [COMPONENT_BOUNDARIES.md](COMPONENT_BOUNDARIES.md)
**Boot lifecycle:** [BOOT_AND_EXECUTION.md](BOOT_AND_EXECUTION.md)
**Security:** [SECURITY_ARCHITECTURE.md](SECURITY_ARCHITECTURE.md)

The order is based on trust and interface dependencies. A visual shell, package manager or Linux guest must not become a substitute for a verified seL4 service graph.

## 0. Project baseline and architecture specification

**Step 3 documentation baseline**

**Current evidence**
- [x] Step 1 forensic audit on phase1/foundation-audit.
- [x] Step 2 exact source/toolchain pinning for AArch64 QEMU ARM virt.
- [x] Step 2 successful QEMU boot and serial readiness marker.
- [x] Step 2 byte-identical root-task ELF across two clean builds.
- [x] Distinguish the seL4 root-task experiment, Swift/Linux Satilite experiment and Rust/Linux ORBIT runtime.
- [x] Define one hardware owner, native ORBIT services and optional Linux guest topology.
- [x] Publish component, boot, decision and security contracts.
- [ ] Obtain maintainer review of the architecture and freeze the first service/IPC manifest.

**Exit gate:** one approved architecture baseline, no conflicting sibling-kernel boot flow, repository and license ownership understood, and Step 2 reproducible artifact retained.

## 1. LunaCore bootstrap and capability-isolation prototype

**Implementation:** `platform/lunacore/step4/`, committed directly to `main`. This is a second AArch64 seL4 image and Cargo workspace; it does not modify the original Step 2 root-task source, overlay or binary.

**Implemented in source**
- [x] Carve a bounded 16 MiB root construction Untyped pool and enforce object-count/byte accounting.
- [x] Delete original boot Untyped caps after creating the bounded pool; delegate a separate 64 KiB Untyped pool only to the service.
- [x] Create one service and five independent probe tasks with distinct TCBs, CSpaces, ASID-assigned VSpaces and IPC buffers.
- [x] Map task-specific ELF frames, zero destination pages, reject writable/executable overlap and apply execute-never to non-executable pages.
- [x] Delegate a receive-only service endpoint and a send-only, non-granting application endpoint with badge `0x201`.
- [x] Map a private canary only in the service VSpace; provide separate read and write probes.
- [x] Add unassigned-endpoint, device-address and service-pool retype probes.
- [x] Configure per-task kernel fault endpoints, verify badges/labels and suspend faulted tasks.
- [x] Delete construction-only root pool, temporary fault slots, source endpoint/notification/fault caps, ASIDControl, IRQControl, DomainSet and BootInfo frame.
- [x] Inventory active mapping and ASID capabilities that must remain live while child VSpaces exist.
- [x] Preserve the Step 2 build/positive/negative QEMU path as the first regression gate and append a separate Step 4 build/test.

**CI acceptance gate — pending evidence**
- [ ] Step 2 regression build, clean-build hash comparison and positive/negative QEMU boots pass on the current `main` head.
- [ ] Step 4 bootstrap emits one ready marker and creates six unique child tasks.
- [ ] Authorized IPC succeeds; unassigned endpoint invocation produces a CapFault.
- [ ] Private canary read and write attempts produce VMFaults.
- [ ] Unmapped device-address load produces a VMFault. This is not an IOMMU/DMA test.
- [ ] Service-pool retype attempt without an Untyped cap produces a CapFault; service allocation accounting remains stable.
- [ ] All faults are contained, the service remains responsive, and the final marker appears once.
- [ ] Two clean Step 4 builds produce identical bootstrap and child ELF hashes.
- [ ] CI uploads the serial log, test report, event-sourced capability inventory, boot ELF, hashes and checksums.

**Residual authority:** the initial root task retains its CNode/VSpace/TCB, root image/IPC mappings, ASID pool, active frame/page-table mapping capabilities, child TCB administration caps and health/fault endpoints. These are disclosed, not described as full self-demotion. A QEMU success does not prove formal security properties, physical device isolation or DMA/IOMMU behavior.

Detailed contracts: [LUNACORE_BOOTSTRAP.md](LUNACORE_BOOTSTRAP.md), [CAPABILITY_MODEL.md](CAPABILITY_MODEL.md), [ISOLATION_TESTS.md](ISOLATION_TESTS.md), [COMPOSITION_FRAMEWORK.md](COMPOSITION_FRAMEWORK.md).

**Exit gate:** do not mark Step 4 complete until the main-branch workflow proves the original Step 2 regression, both clean Step 4 builds, all runtime faults/positive IPC, and the uploaded machine-readable report.

## 2. Core service composition and device boundaries

Dependencies: Stage 1 capability allocation, IPC contract and service lifecycle.

Build the always-on service graph in small increments:
- Console/UART driver and console service, then login/session and diagnostics.
- Interrupt and timer service integration for the chosen platform.
- Device inventory, per-driver capability manifests and restart/timeout behavior.
- Storage driver interface and a read/write block service.
- Filesystem namespace service and per-user/app data namespaces.
- Audit and health event pipeline.
- Network NIC driver, network stack, DNS/transport service and policy broker.

Develop storage, console and network work in parallel only after their common IPC, capability and failure contracts are versioned. No service receives raw authority merely to simplify integration.

**Exit gate:** each service has a separate task and explicit caps; negative IPC/capability tests pass; service crash cannot expand authority; boot and shutdown follow the lifecycle specification; storage recovery survives crash injection.

## 3. Native ORBIT application supervisor

Dependencies: bootstrap authority reduction, IPC, task/object allocator, storage service and audit.

Build the minimum native ORBIT execution path:
- ORBIT supervisor as a distinct seL4 task with a bounded application object pool.
- Policy evaluator that has no task-creation or device authority.
- Signed or development-only app manifest parser with explicit ABI and requested capabilities.
- One application per task isolation identity.
- Memory and scheduling budgets, app-private storage handles and bounded IPC.
- App start/stop/fault/reap and object-pool reclamation.
- Broker-mediated resource grants and revocation.
- Escape-style tests for app-to-app CSpace, VSpace, endpoint, storage and resource isolation.

The initial test app should be intentionally small and untrusted. The supervisor must prove denial as well as successful launch.

**Exit gate:** an app can perform only operations authorized by its manifest and assigned capability set; two apps cannot access one another’s memory, endpoints or private data; failed launches clean up partial objects; supervisor restart does not create a privilege escalation path.

## 4. Resource brokers and application permissions

Dependencies: native ORBIT launch, storage/filesystem, network stack and device drivers.

Implement narrow resource APIs:
- File and directory selection handles.
- App-private storage and temporary storage.
- Network connect requests, exact destination policy, DNS binding and timeouts.
- Console, clipboard, screen, camera, microphone and input access only when the corresponding device/session service exists.
- Removable-device and peripheral brokers.
- Secrets and credentials broker with explicit key lifecycle and no secret in app environment variables.
- Structured audit for grant, deny, revoke, expiry and service fault.

Revocation-sensitive resources stay in the broker; raw capabilities that cannot be revoked must be marked as one-shot/non-revocable and described honestly.

**Exit gate:** every resource API has negative tests, caller authentication, quota/rate limits and a tested crash/revocation path. No app gets network or device access by default.

## 5. LunaPM secure package and system update foundation

Dependencies: filesystem transaction API, signed boot trust roots, service ABI and app manifest format.

Rebuild LunaPM as a system component, keeping the current Python tool as developer tooling only:
- Versioned package metadata with immutable payload digest, architecture, ABI, dependencies, publisher key ID, requested capabilities and license/provenance information.
- TUF root/targets/snapshot/timestamp roles, delegated publishers, threshold policy where appropriate, metadata expiry, consistent snapshots and rollback/freeze handling.
- Secure archive parser, path/link safety, staging namespace and transaction journal.
- Dependency graph resolution and explicit package conflict policy.
- Atomic package activation and rollback.
- System bundle updater separated from package updates.
- Offline signing, key rotation/revocation, SBOM and provenance artifacts.
- No privileged arbitrary Config/Compile/Install script execution from a package recipe.

**Exit gate:** mirror compromise, stale metadata, expired metadata, invalid signature, package digest mismatch, malicious archive, disk-full and power-loss tests all fail safely. An online key or single mirror compromise cannot install arbitrary code.

## 6. Tell language and module ecosystem

Dependencies: app/task ABI, package manifest, capability declarations and ORBIT launch interface.

Do not begin with a large compiler implementation. First publish:
- Tell language purpose and threat model.
- Type/memory safety requirements and allowed FFI policy.
- Module manifest and target architecture rules.
- Versioned service IPC interface contract.
- Capability declaration vocabulary that maps to real broker policy but cannot mint authority.
- Module build, signing, installation, compatibility and deprecation lifecycle.
- Separate-task execution rule for untrusted modules.

Compiler implementation may proceed in parallel with package-manager metadata after the ABI contract has been approved. A compiler output is untrusted until package signature and manifest validation pass. Modules must not become dynamic in-process plugins in privileged services.

**Exit gate:** a small module can compile for the supported target, install from a signed package and run as a separate task using one explicitly delegated endpoint; invalid or incompatible modules are rejected.

## 7. TUI-first user environment

Dependencies: console service, login/session identity, package API and ORBIT launch API.

Build a functional, low-dependency host interface:
- Login/session and recovery console.
- Shell, command discovery, help and diagnostics.
- App launch/status/stop and permission request/denial explanation.
- Package search/install/remove/update workflows through LunaPM.
- Service, hardware, network and storage status.
- Accessible keyboard navigation and serial fallback.
- Consistent error messages and audit visibility without exposing secrets.

The TUI remains an unprivileged client. It must not directly alter capability maps, install packages, mount storage or open devices.

**Exit gate:** a user can boot, log in, inspect system health, install a signed app, launch it, deny/approve a permission and recover from a failed package/service using only the TUI.

## 8. Optional Linux guest and graphical environment

Dependencies: stable LunaCore capability/service graph, virtual device backends, platform memory/interrupt configuration, VMM threat model and host resource brokers.

Only start this phase if compatibility needs justify the additional TCB:
- Select and pin an official seL4 VMM implementation and its complete source manifest.
- Build and test the VMM on the same selected seL4 platform.
- Assign guest RAM, vCPU state and virtual device endpoints using explicit caps.
- Provide virtual storage/network/console backed by host services; never pass host physical devices or root capabilities to the guest.
- Validate guest boot, pause, destroy, restart, resource quotas and malicious-guest containment.
- Keep Linux guest updates separate from LunaCore boot/update trust.
- Only then consider GNOME/KDE bundles and the Linux-native KernelGhost-gif/orbit runtime inside the guest.

**Exit gate:** independent adversarial review of VMM/device-model boundaries, guest RAM isolation, virtual-device input validation, storage/network mediation and host recovery. A guest root compromise must not cross into host services.

## 9. Hardware, trusted boot, recovery and release assurance

This work begins in parallel with Stage 2 hardware bring-up, but production claims require it before a public security release:
- Select one physical reference board with a documented seL4 platform configuration and driver availability.
- Verify secure boot chain and image signature/revocation behavior on actual hardware.
- Evaluate and test IOMMU/SMMU and DMA isolation.
- Provision TPM 2.0 if available; validate measurement log and sealing policy.
- Implement signed system bundles, A/B slots or equivalent atomic activation and anti-rollback.
- Build recovery media/image and test power-loss, corrupt-slot and compromised-mirror cases.
- Publish SBOM, license inventory, provenance, source revisions, build logs, test artifacts and known limitations.
- Commission independent review of seL4 configuration, bootstrap, ORBIT, drivers, storage, network, updater and optional VMM separately.

**Exit gate:** release-specific hardware matrix; verified boot and update/rollback tests; recovery; adversarial service/app isolation tests; independent review; explicit residual-risk report. A green CI build is not a security certification.

## Parallel work and dependency rules

| Workstream | May start when | Can run in parallel with | Must wait for |
|---|---|---|---|
| Architecture and IPC specifications | Step 3 baseline | Boot manifest, test harness, platform research | Final service ABI approval before integration |
| Bootstrap/capability prototype | Step 4 | Documentation and negative-test design | Stable boot object/capability inventory |
| Console/UART driver | Initial capability prototype | Storage/network design | Console service IPC contract |
| Storage driver/filesystem | Capability prototype and block API | Network driver | Storage namespace and transaction contract before package manager |
| Network stack/broker | Capability prototype and device API | Storage work | Network endpoint and policy contract before app grants |
| ORBIT supervisor | Task/object-pool prototype | Broker implementation, policy schema | Capability pool and service interface stability |
| LunaPM | Package metadata and filesystem APIs | Tell ABI specification | Signed artifact and transaction interfaces before production install |
| Tell compiler | Module/IPC ABI approval | LunaPM schema design | ABI, target and task launch contract before runtime integration |
| TUI | Console and service APIs | ORBIT/LunaPM backend development | Stable user/session and permission request interfaces |
| Linux guest | Stable host services and VMM decision | Optional guest image research only | Core host, device and security acceptance gates |
| GNOME/KDE | Verified Linux guest | Guest integration | Guest VMM and storage/network mediation |

## Repository and ownership work

- Keep LunaCore and native ORBIT together during initial bring-up, as issue #1 requests, but separate their crates/modules and API contracts.
- Keep Linux-specific runtime and compatibility code in KernelGhost-gif/orbit. Do not import its Linux syscalls into LunaCore.
- Treat Neonwave175/Orbit as upstream source history for the existing seL4 bring-up; pin revisions and resolve licensing before moving code.
- Treat Neonwave175/Luna as an experimental recipe builder, not a privileged package manager.
- Pause custom Qt/QML as an OS priority. Optional GUI work follows the guest decision.
- Maintain the original Linux ADRs and security proofs as Linux compatibility documentation. Do not silently rewrite their scope.

## Current verified baseline and status

| Item | State | Evidence |
|---|---|---|
| Phase 1 foundation audit | Merged into `main` | PR #3 and `docs/FOUNDATION_AUDIT.md` |
| Step 2 AArch64 seL4/QEMU boot | Verified in the stated simulation scope | Actions run 51377624105 and [Step 2 contract](LUNACORE_STEP2.md) |
| Step 2 root-task reproducibility | Verified on the same hosted runner/build environment | Matching SHA-256 `a39ec658e4885ca678a7ff2d7ed5785808cd5fbfabafa1e46ad1249440eeeb18` |
| Step 3 architecture baseline | Merged into `main` | PR #3; architecture/security documents |
| Step 4 capability prototype | Source implementation committed to `main`; CI acceptance pending | `platform/lunacore/step4/` and `scripts/lunacore-step4-build.sh` |
| Step 4 runtime isolation | Pending CI test evidence | QEMU tests and machine-readable checker |
| Physical hardware and DMA isolation | Not tested | QEMU user-mode address-translation probe only |
| Formal verification of the composed system | Not established | No proof of the composed LunaOS system |
| Native ORBIT production supervisor | Not implemented | Step 4 is a bounded bootstrap proof-of-concept |
| LunaPM production trust and Tell runtime | Not implemented | Future milestones |
| Linux guest and graphical environment | Not implemented | Requires a later, separately reviewed VMM decision |

## Recommended Step 5 deliverable

**Core service composition and device boundaries.**

Build the smallest always-on service graph on top of the task and capability primitives:

1. Define a declarative service manifest with bounded object pools, task images, capability recipients and IPC versions.
2. Move task lifecycle, fault monitoring and restart policy into a narrow supervisor task. Define a safe handoff for retained mapping and ASID authority rather than allowing the initial root task to become the permanent manager.
3. Introduce a versioned IPC contract for a console service and one device-independent service.
4. Add task/service lifecycle tests covering startup, timeout, fault, suspend, restart and resource reclamation.
5. Start the UART/console driver only after its device mapping, IRQ ownership and service boundary have an explicit capability specification. Keep raw device and IRQ authority out of applications.
6. Evaluate CapDL for a reviewed static boot object/capability graph while preserving a Rust-based dynamic supervisor for future ORBIT launches.

Do not combine this with a complete filesystem, network stack, Linux guest, LunaPM, Tell compiler or desktop. Step 5 should strengthen service composition, handoff and lifecycle contracts before adding broad subsystems.
