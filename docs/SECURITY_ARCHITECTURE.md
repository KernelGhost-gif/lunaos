# LunaOS Security Architecture

**Status:** Target security architecture and threat model. All controls below are design requirements unless explicitly marked as verified evidence.
**Architecture baseline:** [ARCHITECTURE_BASELINE.md](ARCHITECTURE_BASELINE.md)
**Boundary contract:** [COMPONENT_BOUNDARIES.md](COMPONENT_BOUNDARIES.md)

---

## 1. Security objective

LunaOS aims to make least authority the normal execution model. A compromised application should not be able to:

- Read or modify another app’s memory, private data or IPC endpoints.
- Access the host filesystem or user data without a scoped broker grant.
- Change kernel, boot or service configuration.
- Obtain device/MMIO, interrupt, DMA, global scheduling or physical memory authority.
- Create another task or add capabilities outside its delegated object space.
- Obtain network access merely because the machine is connected.
- Persist outside its own data namespace or authorized package state.
- Exhaust unbounded shared resources without hitting quotas and supervisory limits.

The primary host security boundary is seL4 capability isolation. ORBIT decides which capabilities an app may receive and brokers mediate higher-level resources. The kernel enforces the capability checks. A permission prompt is not enforcement.

No security design can guarantee protection against every firmware flaw, malicious device, hardware defect, kernel vulnerability, side channel, signing-key compromise or physical attack. Security claims must identify the exact hardware, kernel configuration, boot image, policy and test evidence.

## 2. Threat model

### Assets

1. Integrity of the firmware-to-kernel boot chain, system image, service graph and boot-state metadata.
2. Confidentiality and integrity of app data, user files, credentials, service secrets and package signing trust.
3. Isolation of applications, Tell modules, user sessions and optional guest VMs.
4. Integrity of service endpoints, capability maps, package manifests, repository metadata and update transactions.
5. Confidentiality and availability of storage, network, console, camera, microphone, USB and other resources.
6. Audit records used to investigate grants, denials, installs, updates, service crashes and security incidents.
7. Availability of the boot/recovery path and ability to restore a known-good system after a failed update.

### Adversaries

- Malicious application or Tell module.
- Compromised package, malicious archive or malicious module compiler input.
- Malicious or compromised repository mirror or package maintainer.
- Compromised user-space service, device driver or optional Linux guest.
- Remote network attacker targeting a service or application.
- Malicious removable device, NIC firmware or DMA-capable peripheral.
- Local user attempting to access another session or elevate privileges.
- Attacker with physical access attempting boot rollback, removable-media boot or firmware modification.
- Compromised build, release, repository or signing infrastructure.
- Compromised firmware, CPU, memory controller or hardware root of trust.

### Security assumptions

- The selected seL4 kernel build corresponds to the configuration and architecture whose security claims are being made.
- CPU, MMU, interrupt controller, memory controller and firmware implement their documented isolation behavior.
- Device DMA is constrained by a supported IOMMU/SMMU configuration or by a reviewed device/platform assumption. CPU-side capability checks do not automatically constrain arbitrary DMA.
- Boot and update signing keys remain under the governance policy defined for their roles.
- A privileged driver, filesystem server, VMM or ORBIT supervisor can affect the resources it controls; those components receive dedicated review and minimal authority.
- A compromised app is not assumed to be honest, even when its package signature is valid.

### Out of scope for the first functional system

- Protection against a fully compromised CPU, firmware or physical hardware trust anchor.
- Defeating all speculative-execution and microarchitectural side channels.
- Remote attestation service and cloud trust/verifier infrastructure.
- Multi-device distributed ORBIT control plane.
- Production Linux guest and its compatibility boundary.
- Production key handoff to a Linux guest.
- Post-quantum transition as an initial boot requirement.
- Formal proof of the entire operating system or of all device drivers.

## 3. Trust zones and TCB

| Zone | Contents | Trust treatment |
|---|---|---|
| Z0 Platform | CPU, RAM, firmware, UEFI variables, TPM, interrupt controller, IOMMU/SMMU, peripherals | Hardware/firmware trust assumptions; platform-specific validation required |
| Z1 Boot chain | UEFI Boot Manager, authorized Luna loader, manifest verifier, seL4 kernel image, initial system image | TCB; signature and rollback checks are mandatory |
| Z2 Kernel | Exact seL4 build and configuration | Core TCB; claims limited to matching verified configuration and assumptions |
| Z3 Bootstrap | Initial root task during initial capability delegation | Temporary TCB; must be capability-audited and reduced after startup |
| Z4 Security authorities | ORBIT supervisor, device drivers with DMA/MMIO, storage service, network broker, package transaction service, updater, optional VMM | Privileged, separate and individually reviewed; authority must be narrowly scoped |
| Z5 Policy and UI | Policy evaluator, login, TUI, settings, package client, Tell compiler | Must not possess global resource authority; UI is not enforcement |
| Z6 Workloads | Native apps and Tell module tasks | Untrusted; isolated by per-task capabilities and brokered resources |
| Z7 Optional guest | VMM plus Linux guest | VMM is host TCB; guest kernel is not host TCB but is trusted by guest apps only |

The seL4 kernel is not the only component that matters to system security. A service that receives a device capability, root filesystem authority, VM control, key-release ability or task-creation pool is security-critical even though it runs in user space.

## 4. Secure and verified boot

### 4.1 Authentication chain

The desired chain is:

1. Platform firmware starts an authorized EFI loader under its Secure Boot policy.
2. The Luna loader verifies a signed boot manifest against an enrolled project key or an authorized delegated key.
3. The manifest identifies the exact seL4 kernel, initial root-task/system-composition image, platform configuration, image digests, lengths, versions and compatible update metadata.
4. The loader rejects hash, signature, platform, version and revocation mismatches.
5. The loader transfers control to the verified seL4 image and exact initial system image.
6. seL4 starts the root task. The root task verifies that the runtime platform configuration matches the declared system manifest before creating services.
7. Each later service image or module is verified before it is made executable or started.

UEFI Secure Boot checks EFI images using the firmware authorization and forbidden signature databases. It does not automatically verify every raw kernel payload or service image read by a later loader. The Luna loader must authenticate those payloads explicitly.

### 4.2 Key roles and governance

Use separate signing roles rather than one all-powerful online key:

- **Boot root:** offline, threshold-authorized root for loader/boot policy updates and signing-key rotation.
- **Boot release role:** signs authorized boot bundle metadata and images under the boot root policy.
- **System targets role:** signs system image targets and their digests.
- **Package targets/delegated roles:** sign package metadata and publisher delegations.
- **Recovery role:** authorizes signed recovery images and emergency repair bundles.
- **Development keys:** never accepted by production boot policy.

Private signing keys are not placed in Git repositories, ordinary CI variables or developer machines used for day-to-day application work. Signing services must use hardware-backed or offline key protection and documented rotation/revocation procedures.

The exact algorithms and platform support matrix remain unresolved. Use standard, reviewed implementations. Do not invent a boot-signature format or key protocol. Ensure the manifest format, canonical serialization and signature domain separation are specified before signing production images.

### 4.3 Measured boot

Where TPM 2.0 is available and correctly provisioned:

- Record firmware, loader, kernel, platform configuration and system-image measurements in the relevant PCRs.
- Retain an event log that explains which objects produced the PCR measurements.
- Seal locally held secrets only to an explicit PCR policy and version policy.
- Treat attestation as a future verifier workflow; do not export measurements or user state without a privacy and authorization policy.

PCR values are accumulated measurements, not a simple “secure” bit. An event log is required to interpret them. A measured boot does not replace image signature enforcement.

### 4.4 Anti-rollback

- Boot bundle and boot policy have monotonic version identifiers.
- The loader refuses a lower version than the device policy permits.
- Recovery images are signed and versioned; recovery cannot silently disable anti-rollback.
- TUF metadata versions and expiration prevent repository rollback/freeze, while device boot-state metadata prevents booting a vulnerable old system image.
- The monotonic state storage mechanism (TPM NV, secure firmware variable, or another platform root) must be selected per physical board and tested for power loss and wear. This is unresolved.

## 5. Capability security and app isolation

### Native seL4 apps

The app receives a CSpace/VSpace/TCB of its own, bounded memory, scheduling budget, and only the endpoints required for authorized operations. It does not receive global untyped memory, device capabilities, IRQ control, root CNode, arbitrary physical frames or host filesystem authority.

The ORBIT supervisor is authorized to construct app tasks only from a designated application pool. The policy evaluator cannot create tasks or transfer capabilities. Resource brokers own the underlying storage/network/device resources and issue narrow service endpoints only after an independent authorization check.

### Default-deny rules

- No file or directory access except app-private storage and explicit user-granted handles.
- No network endpoint by default.
- No raw device access.
- No screen, microphone, camera, clipboard or input capture unless granted through a separate service and visible session policy.
- No app-to-app IPC unless a declared service interface explicitly authorizes it.
- No global scheduling, interrupt or memory-mapping authority.
- No ambient secret or system update key.

### Capability lifetime and revocation

Capabilities are unforgeable authority tokens, but revocation is not a magic operation that undoes every effect of a capability already copied elsewhere. For revocable file, device, session or network access, retain the underlying resource in a broker and expose mediated operations. Revocation terminates the broker path and, where necessary, the dependent task/session.

A package manifest can request a permission but cannot grant it. A TUI can record user intent but cannot mint a capability. Only a service holding the appropriate authority may create and delegate the actual kernel capability.

## 6. Privileged services and failure containment

Every privileged service must define:

- Exact capabilities and object pools it owns.
- IPC version and request-size limits.
- Rate limits, quotas, cancellation and timeout behavior.
- State persistence and crash recovery.
- Which dependents fail closed when the service is unavailable.
- Audit events for authorization, mutation and denial.
- How its authority is destroyed or reduced at shutdown/restart.

High-risk services are separated:

- ORBIT supervisor: app creation and capability delegation only.
- Device driver: one hardware class and its bounded buffers.
- Storage/filesystem: block and namespace authority; no network/device control.
- Network broker: connection policy and session endpoints; no package-store or boot-state authority.
- LunaPM verifier: read-only signature/metadata validation.
- LunaPM transaction service: scoped package-store writes.
- System updater: signed boot-state transitions and anti-rollback metadata.
- VMM (if added): VM lifecycle and virtual-device state only.

A compromised application should not be able to crash a core service by unbounded IPC, but a service crash must be treated as loss of the service’s resource domain. Supervisors may restart from verified images and validated state; they must not restore broad authority merely to improve availability.

## 7. Storage, integrity and encryption

### System and package data

- Keep the boot/system image immutable or integrity-verified.
- Separate system image, package store, user state, app-private state and update staging.
- Validate every archive before activation. Reject traversal, link escape, duplicate entries, malformed names and unbounded expanded sizes.
- Use content digests and signed package metadata. A file path is not an immutable identity; verify the exact bytes that are installed and executed.
- Use transactional staging and atomic activation. The previous state remains recoverable until the new one is committed.

### At-rest encryption

The storage encryption format and key hierarchy are unresolved. Before implementation, specify data classes, integrity protection, nonce/tweak rules, power-loss behavior, recovery, key rotation and erasure.

NIST SP 800-38E approves XTS-AES for confidentiality of block-oriented storage, but explicitly states it does not authenticate data or its source. Encryption alone does not detect malicious ciphertext modification. Select an independently reviewed integrity strategy and storage design; do not invent a custom sector format.

### Existing encryption experiment is not production evidence

The current Neonwave175/Orbit L4 source contains a predictable test key generated from byte indices in main.rs. Its aes256.rs also includes a project-specific constant XOR in its AES key schedule (the array named BHUVAN). This is not a standard AES-256 key schedule as specified by FIPS 197, and the current code has not passed a standard cryptographic test-vector review. The code also uses a hand-built XTS implementation. The Step 2 QEMU test only initializes VirtIO and reaches the serial TUI; it does not exercise encryption/decryption correctness, integrity or key protection.

Do not reuse that test key or claim current disk encryption is secure. Replace the experiment only after an independent cryptographic design review; no key handoff is part of this phase.

## 8. Network security

- Native applications receive no network capability by default.
- A network broker evaluates app identity, user grant, destination, protocol, port, lifetime and traffic budget.
- The NIC driver and network stack are separate from the policy evaluator and TUI.
- DNS resolution and connection destination must be bound to one decision to avoid time-of-check/time-of-use and rebinding inconsistencies.
- Host management endpoints are not exposed to apps.
- Remote management, if ever introduced, requires an authenticated transport, device identity, replay protection, authorization, rate limiting and audit. The distributed gRPC design in Linux ORBIT is not automatically trusted by native ORBIT.

## 9. Package and update supply chain

Adopt TUF role semantics:

- Root metadata establishes keys, thresholds and authorized role assignments.
- Timestamp metadata bounds freshness and detects freeze/rollback attempts.
- Snapshot metadata binds a consistent set of targets metadata.
- Targets metadata binds package/system targets to cryptographic digests and lengths.
- Delegated targets roles can separate package namespaces/publishers without giving every publisher root authority.
- Root changes require a valid continuity chain and threshold policy.

TUF is a repository metadata design, not the complete device boot chain. Boot bundle signatures and device anti-rollback state remain separate controls.

Package update steps are verify → stage → validate → atomically activate → audit. A package does not run its own post-install shell script with system authority. System update steps are separately signed and activate a complete bootable image/slot with recovery protection.

## 10. Device and DMA security

- A device driver receives only the MMIO pages, interrupt capability and memory pool required for its hardware.
- DMA buffers are bounded and explicitly mapped.
- Where hardware provides an IOMMU/SMMU, configure it before untrusted or less-trusted drivers operate and test negative DMA accesses.
- If the selected platform lacks a suitable IOMMU/SMMU configuration, the device threat model must explicitly treat that driver/device as more trusted or disallow it.
- Never infer DMA isolation from a successful QEMU boot or from seL4's general capability model.
- Interrupt storms, malformed descriptors, device reset and hot removal need failure-injection tests.

The seL4 caveats document describes assumptions about DMA-capable devices; the exact verified configuration and board matter. The Step 2 QEMU ARM virt result is a simulation bring-up, not an IOMMU assurance result.

## 11. Cryptographic standards and migration

Use established standards and reviewed implementations. Crypto agility is a policy and artifact-versioning requirement, not permission to invent algorithms.

- **Classical signatures:** select an algorithm and parameters supported by the boot firmware, loader toolchain, repository client and target platform. The existing Linux launchd Ed25519 verifier is not the LunaCore boot verifier.
- **PQC key establishment:** NIST FIPS 203 defines ML-KEM for establishing shared secrets. It is not a digital signature algorithm.
- **PQC signatures:** NIST FIPS 204 defines ML-DSA; FIPS 205 defines SLH-DSA. Evaluate them for package metadata, boot/update signatures and device identity migration when the target firmware and tooling can support them.
- **Hybrid migration:** define a versioned signature/key policy and migration tests before combining classical and PQC signatures. Do not create a proprietary hybrid protocol.
- **Password-derived keys:** if user passwords derive local unlock material, use a standard password KDF with parameter policy and rate limiting. This is separate from boot image signatures and package signing.

No PQC implementation is currently part of the seL4 boot image proven in Step 2. Hardware, boot firmware and available cryptographic libraries remain compatibility constraints.

## 12. Security levels: initial functional system versus advanced goals

### Minimum architecture for the first functional LunaOS

- Pinned reproducible seL4 build and explicit supported platform declaration.
- Trusted loader path that verifies the kernel and initial system image; signed service manifest.
- Capability-audited bootstrap with bounded service pools.
- Isolated ORBIT supervisor, policy evaluator and at least one service broker.
- One untrusted app task with separate CSpace/VSpace and explicit capabilities.
- Default-deny task creation and resource access.
- Serial TUI and health/audit output using an unprivileged client interface.
- Verified package metadata and safe staging before package installation is enabled.
- Fail-closed service launch and recovery behavior.
- Repeatable QEMU tests, then physical-board validation before a hardware release.

### Advanced security goals

- Measured boot with TPM-backed event log and policy-bound secret sealing.
- Signed A/B system slots, rollback-resistant boot state and recovery image.
- Independent build provenance, SBOM, reproducible release comparisons and offline threshold signing.
- Hardware IOMMU/SMMU and DMA adversarial tests for all supported boards.
- TUF root rotation, delegation, threshold drills and mirror/key-compromise exercises.
- Independent review of ORBIT, brokers, storage and VMM.
- Formal verification of selected kernel/configuration properties and bounded service invariants.
- Fuzzing of manifest/IPC/archive parsers and hardware-facing protocols.
- PQC/hybrid crypto migration when the selected platform and firmware support it.
- Optional Linux guest and its separately reviewed VMM/device model.

These goals must be delivered incrementally with evidence; they are not preconditions to writing the first serial TUI or testing a single isolated app, but the release claims must remain limited until each control is active.

## 13. Verification and security acceptance matrix

| Area | Required proof or test | Current state |
|---|---|---|
| Boot image integrity | Signature/hash tamper test before seL4 handoff | Designed; not implemented |
| Measured boot | TPM event log and PCR policy validation | Designed; platform unresolved |
| Root capability delegation | Compare declared/observed CSpaces; negative capability tests | Designed; not implemented |
| App isolation | App A cannot read App B frames, endpoints or storage | Designed; not implemented |
| Policy default-deny | Unknown grant/permission and evaluator failure deny | Designed; not implemented |
| Broker revocation | Stop mediated operations and dependent sessions | Designed; not implemented |
| Storage integrity | Corrupt package/image/file blocks and verify detection | Designed; filesystem unresolved |
| Update rollback | Downgrade, expired metadata and interrupted activation tests | Designed; not implemented |
| Network egress | No endpoint by default; exact grants and DNS/connection binding | Designed; not implemented |
| DMA isolation | IOMMU/SMMU negative tests on each board | Not verified by Step 2 |
| Driver containment | Malformed device responses, IRQ storms, reset and recovery | Not implemented |
| Audit integrity | Denial/grant/start/stop/update event coverage and failure policy | Designed; not implemented |
| Service availability | Crash/restart and resource-exhaustion fault injection | Designed; not implemented |
| Crypto correctness | Standard test vectors, independent review and key lifecycle tests | Current L4 experiment not verified; not production |
| Optional Linux guest | VMM guest escape, device model and host boundary tests | Future; not implemented |

A green build, successful QEMU boot or bounded formal proof is a narrow item of evidence. None is a system-wide security certification.

## 14. References

- [seL4 capability model](https://docs.sel4.systems/Tutorials/capabilities.html)
- [seL4 root task and initial privilege](https://docs.sel4.systems/projects/rust/tutorial/root-task/)
- [seL4 DMA caveats](https://github.com/seL4/seL4/blob/17.0.0/CAVEATS.md)
- [AArch64 seL4 verified configurations](https://docs.sel4.systems/projects/sel4/verified-configurations.html)
- [UEFI Secure Boot and image authentication](https://uefi.org/specs/UEFI/2.10/32_Secure_Boot_and_Driver_Signing.html)
- [TCG TPM 2.0 architecture and PCRs](https://trustedcomputinggroup.org/wp-content/uploads/Trusted-Platform-Module-2.0-Library-Part-1-Architecture_Version-185_pub.pdf)
- [NIST SP 800-193 Platform Firmware Resiliency](https://csrc.nist.gov/pubs/sp/800/193/final)
- [The Update Framework specification](https://theupdateframework.github.io/specification/latest/)
- [NIST SP 800-38E XTS-AES storage confidentiality](https://csrc.nist.gov/pubs/sp/800/38/e/final)
- [NIST FIPS 203 ML-KEM](https://csrc.nist.gov/pubs/fips/203/final)
- [NIST FIPS 204 ML-DSA](https://csrc.nist.gov/pubs/fips/204/final)
- [NIST FIPS 205 SLH-DSA](https://csrc.nist.gov/pubs/fips/205/final)
- [NIST key-management lifecycle overview](https://csrc.nist.gov/Projects/key-management/faqs)
