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

## 1. LunaCore bootstrap and capability-delegation prototype

**This is the recommended Step 4 milestone.**

Build a small seL4 system composition that proves the initial root task can delegate limited authority to isolated service and application tasks. Do not rewrite the existing Step 2 root task as an unreviewed refactor. Preserve its successful image and QEMU boot test as a regression target; implement the capability prototype as a separate test image or isolated branch of the bring-up code.

Deliverables:
- Pinned seL4 kernel, Rust toolchain, target configuration and loader inputs identical to the Step 2 lock unless a justified revision is separately reviewed.
- A declarative boot/service manifest describing task images, memory/object pools, endpoints, scheduling budgets and intended capabilities.
- Minimal root task that validates the manifest, allocates a bounded set of objects, creates child CSpaces/VSpaces/TCBs and delegates only listed capabilities.
- A privileged service task with one test endpoint and one resource pool.
- An untrusted probe application with its own CSpace/VSpace and only one endpoint capability.
- Machine-readable capability inventory before and after delegation.
- Negative tests that attempt to invoke an unassigned endpoint, map an unauthorized frame, access a device capability and allocate outside the app pool.
- A defined bootstrap authority reduction/handoff test. If any broad capability must remain, document why and how it is constrained.
- Positive and negative QEMU serial tests, deterministic ELF build comparison and retained artifact hashes.

**Not in Step 4:** full ORBIT, filesystem, network stack, LunaPM, Tell, Linux guest, desktop environment or production key handoff.

**Exit gate:** QEMU shows the bootstrap creating at least one isolated service and one untrusted task; IPC works only through the assigned endpoint; all unauthorized capability tests fail; the final capability inventory matches the manifest; the bootstrap no longer holds unexplained global authority; the image reproduces.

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
| Phase 1 foundation audit | Complete | phase1/foundation-audit branch and docs/FOUNDATION_AUDIT.md |
| Step 2 AArch64 QEMU boot | Verified in stated scope | GitHub Actions run 51377624105; serial log and artifact |
| Root-task reproducibility | Verified in same runner/build environment | Matching SHA-256 a39ec658e4885ca678a7ff2d7ed5785808cd5fbfabafa1e46ad1249440eeeb18 |
| Physical hardware boot | Unresolved | No physical platform test |
| Capability delegation to independent services | Not implemented | No service graph or capability acceptance tests |
| Native ORBIT app isolation | Not implemented | Current seL4 root task is not an app supervisor |
| LunaPM production trust | Not implemented | Existing Luna 0.9.5 is a shell-recipe experiment |
| Tell compiler/runtime/ABI | Unresolved | No grammar/compiler/runtime or module ABI found |
| Linux guest | Not implemented | No VMM integrated into LunaOS |
| Secure boot / TPM / A-B updates | Not implemented | No boot trust/update pipeline validated |

## Recommended Step 4 deliverable

**LunaCore Bootstrap and Capability Delegation Prototype.**

Build a second, isolated AArch64 QEMU image or test target without rewriting the successful Step 2 root-task image. Demonstrate:

1. The root task reads an explicit service/capability manifest.
2. It creates one service task and one probe application task with separate CSpaces/VSpaces.
3. The service receives only a dedicated endpoint and resource pool.
4. The application receives only the designated client endpoint and its own memory.
5. Positive IPC succeeds; unassigned endpoint, device, frame and allocation attempts fail.
6. The bootstrap capability inventory is compared with the manifest; unused broad capabilities are removed or the retained authority is explicitly documented.
7. Failure to allocate or authorize any required object prevents the application from starting.
8. Root-task and test images reproduce, and QEMU serial artifacts preserve all positive/negative evidence.

Do not implement the Linux guest, full ORBIT, LunaPM, Tell, filesystem, production crypto or custom GUI in Step 4. The deliverable is proof of the first real LunaCore privilege transition, not another large collection of subsystems.
