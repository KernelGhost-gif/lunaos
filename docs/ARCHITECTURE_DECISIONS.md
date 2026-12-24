# LunaOS Architecture Decisions

**Status:** Proposed decisions for the system-architecture baseline.
**Supersession rule:** These decisions establish the target direction. Existing Linux-specific ADRs remain in force for Linux compatibility work unless explicitly amended in that scope.

---

## Decision summary

| ID | Decision | Status |
|---|---|---|
| LUNA-ADR-001 | seL4 owns the physical machine in the baseline | Accepted for the architecture baseline |
| LUNA-ADR-002 | ORBIT is user-level services above seL4, not a kernel or a sibling OS | Accepted for the architecture baseline |
| LUNA-ADR-003 | Keep the two existing ORBIT repositories separate and give them different roles | Accepted |
| LUNA-ADR-004 | Treat the seL4 root task as a temporary maximum-authority bootstrap | Accepted |
| LUNA-ADR-005 | Native application isolation is capability-based task separation | Accepted |
| LUNA-ADR-006 | Linux is a future guest under an seL4 VMM, never a sibling kernel | Accepted as the optional compatibility design |
| LUNA-ADR-007 | TUI-first host; GNOME/KDE only as optional future Linux guest environments | Accepted |
| LUNA-ADR-008 | Static core composition plus bounded dynamic application task creation | Accepted as the model; composition tool unresolved |
| LUNA-ADR-009 | LunaPM is metadata-driven, signed and transactional; no privileged package hooks | Accepted as the design target |
| LUNA-ADR-010 | Tell modules run as separate tasks behind a versioned IPC ABI | Accepted as the isolation model; language/toolchain unresolved |
| LUNA-ADR-011 | Secure boot, measured boot and update trust are separate controls | Accepted |
| LUNA-ADR-012 | DMA/device access is a separate platform trust boundary | Accepted |
| LUNA-ADR-013 | AArch64 is the first implementation target; QEMU is validation only | Accepted for the initial development track |
| LUNA-ADR-014 | Keep legacy Linux policy crates and ADRs in a compatibility scope | Accepted |
| LUNA-ADR-015 | Do not implement Linux guest, production key handoff or production auth in Step 3 | Accepted scope boundary |

## LUNA-ADR-001 — seL4 owns the physical machine

**Decision:** LunaOS boots seL4 as the hardware-owning kernel. The initial baseline has no independent bare-metal hypervisor beneath seL4 and Linux.

**Context:** The project issue says ORBIT runs on seL4 “managed by a bare metal hypervisor” and shows GRUB starting separate LunaCore and Linux branches. The referenced flow does not define who owns the physical address space, interrupts, DMA, device registers, privilege levels or VM exits. A two-kernel diagram is not a hardware ownership model.

**Alternatives evaluated:**

1. **seL4 as the hardware owner:** boot seL4 on bare metal; run native services and applications as seL4 tasks. If needed later, add a VMM under seL4 to manage guest Linux.
2. **Independent hypervisor below seL4 and Linux:** use a separate bare-metal hypervisor to run both kernels.
3. **Sibling kernels launched by GRUB:** let GRUB load seL4 and Linux as parallel branches without a defined VMM or partitioning layer.
4. **Linux-first host:** run Linux as the base OS and use the old Linux ORBIT runtime as the primary application boundary.

**Rationale:** Option 1 uses seL4’s actual microkernel/capability model and the documented ability to run Linux under a VMM. Option 2 adds another highly privileged TCB and a second device/memory ownership model. Option 3 is underspecified and unsafe as an architecture. Option 4 contradicts the latest product direction and does not deliver the intended seL4-native base.

**Consequences:** Firmware/loader, kernel configuration, bootstrap, drivers and any future VMM are reviewed as a chain. Linux is not started independently by GRUB.

## LUNA-ADR-002 — ORBIT is user-level services above seL4

**Decision:** ORBIT is not a kernel, not a hypervisor and not a second operating system. It is a user-level service family running as protected seL4 tasks. Its supervisor arranges task construction and capability delegation; policy evaluation and resource brokers are separate authorities.

**Rationale:** seL4 already supplies the kernel security boundary. A user-space ORBIT subsystem can express higher-level application policy without moving application logic into the kernel or giving one monolithic daemon every resource. The supervisor remains part of the TCB for application isolation, so it must be small and explicitly scoped.

**Consequences:** Do not port Linux namespace/cgroup/seccomp logic into native seL4 ORBIT. Native policy describes capability and IPC rights. Linux-specific policy applies only inside a future Linux guest.

## LUNA-ADR-003 — Keep the three ORBIT identities distinct

**Decision:** Preserve separate source histories and trust assumptions:

- Neonwave175/Orbit L4: current Rust no_std seL4 root-task experiment. Use as the source of the Step 2 bring-up path and selected device/console lessons, then refactor under explicit service boundaries.
- Neonwave175/Orbit Satilite: separate Swift/C Linux namespace-container experiment. It is not a seL4 service. It is not the trusted ORBIT supervisor.
- KernelGhost-gif/orbit: separate Rust Linux-native OCI/container runtime and control-plane prototype. Evaluate only as a guest-local runtime if an optional Linux guest is approved later.

**Rationale:** The projects differ in kernel boundary, language, process model, privileges, license evidence, protocols and maturity. A shared name does not make them interchangeable.

**Consequences:** No code merge, shared API promise, shared release tag or cross-repository dependency is implied by this architecture document. Pin exact revisions and review licenses before any move/vendor operation.

## LUNA-ADR-004 — Root task is a temporary maximum-authority bootstrap

**Decision:** The initial seL4 root task is treated as a privileged bootstrap stage, not as the long-term system manager and not as a place to run user applications. It constructs a bounded service graph, delegates capabilities, audits the resulting maps, and then relinquishes unused authority or enters a restricted maintenance state.

**Rationale:** seL4 starts the root task with capabilities for boot-time objects and memory. The current L4/main.rs uses that authority to enumerate and retype untyped memory and map UART/VirtIO MMIO. That is normal for bring-up, but retaining the same monolithic authority indefinitely would concentrate every trust boundary in one process.

**Consequences:** Step 4 must demonstrate capability scrubbing/teardown and verify generated CSpace maps. Exact self-suspend/restart mechanics remain an implementation task and cannot be assumed from this ADR.

## LUNA-ADR-005 — Native app isolation is capability-based task separation

**Decision:** One untrusted application instance receives its own seL4 task objects and CSpace/VSpace, resource budget, and explicit broker endpoints. No app is given the initial root CNode, global untyped memory, IRQ control, raw device frames, or another app’s memory/endpoints.

**Alternatives evaluated:** a single process hosting in-process plugins; a shared root task with convention-only boundaries; or a separate task per app with capability-limited IPC.

**Rationale:** A task per app makes the kernel's capability checks the authority boundary. In-process plugins and convention-only separation share the host address space and authority of the hosting service.

**Consequences:** Higher memory/object overhead and more IPC are accepted. Shared memory can be used only through explicit frame capabilities, mapped rights and bounded protocols.

## LUNA-ADR-006 — Linux is a future guest under an seL4 VMM

**Decision:** If compatibility needs justify Linux, run it as a virtual machine managed by an seL4 VMM. The host seL4 kernel owns hardware and guest RAM. The VMM owns VM lifecycle and virtual-device state. The guest receives virtual devices only.

**Alternatives evaluated:**
- independent Linux sibling launched by GRUB: rejected because no hypervisor or resource partition owner is defined;
- independent bare-metal hypervisor under both kernels: rejected for baseline because it adds another kernel/TCB;
- seL4 VMM guest: accepted for the optional later path.

**Rationale:** Official seL4 CAmkES VMM examples support the QEMU ARM virt machine and AArch64 Linux guests. This is a documented topology with one hardware owner. It does not imply that LunaOS has implemented a VMM or a guest.

**Consequences:** A VMM, virtual-device models and guest update policy enlarge the TCB and require a separate threat review. The guest can access its own plaintext. Host services must not expose host block devices, TPM keys or root capabilities directly to the guest.

## LUNA-ADR-007 — TUI-first host and optional graphical environments

**Decision:** The first native user experience is a TUI. Core services expose documented APIs independent of the display. GNOME/KDE can later be delivered as optional environments in the Linux guest if there is a clear compatibility need. The custom Qt/QML shell is not a core milestone.

**Rationale:** This follows issue #1, keeps privileged work ahead of visual polish and avoids binding the first release to a large graphics stack. seL4 itself does not ship a desktop environment.

**Consequences:** A usable console/login/session model and service-oriented command tools are required early. GUI development waits until the base service APIs and guest decision are stable.

## LUNA-ADR-008 — Static core composition with bounded dynamic app creation

**Decision:** The always-on core service graph is described declaratively and built reproducibly. Dynamic application instances are created only by ORBIT from a bounded preallocated app-object pool. No package or application may alter the core composition.

**Alternatives evaluated:**
- fully dynamic privileged service graph: flexible but complicates authority auditing and boot ordering;
- fully static system with every app compiled into the boot image: simple but incompatible with a modular package ecosystem;
- static trusted core with bounded dynamic app instances: chosen.

**Composition tool:** Microkit, CAmkES and a CapDL/root-task-based composition were inspected as candidate engineering frameworks. The exact production choice is unresolved because the implementation must prove how the selected framework supports capability-limited dynamic app task construction without giving the supervisor global authority.

**Consequences:** The service manifest, capability graph, object pools and IPC interfaces become release artifacts and require validation. The first prototype should compare frameworks using the same minimal service graph and dynamic-spawn proof.

## LUNA-ADR-009 — LunaPM is signed, metadata-driven and transactional

**Decision:** LunaPM’s production target is a verified package ecosystem with immutable content identities, signed repository metadata, dependency resolution, staging and atomic activation. Package hooks are not executed with privileged system authority.

**Rationale:** Current LunaPM 0.9.5 stores Git recipes and executes caller-provided build/install shell commands using shell=True. That is appropriate only as an experimental developer package builder. It lacks the trust model and transaction guarantees required for an OS package manager.

**Consequences:** Adopt TUF role semantics for repository metadata; design a separate system-bundle update transaction and boot anti-rollback policy. Use standard archive/path defenses and immutable content digests. Do not claim current LunaPM is safe for OS deployment.

## LUNA-ADR-010 — Tell modules execute as separate tasks behind a versioned IPC ABI

**Decision:** Tell modules do not load into ORBIT supervisor, drivers, storage/network brokers or other privileged processes. Each module starts in a separate seL4 task with its own CSpace/VSpace and communicates through typed, versioned endpoints and explicit capabilities.

**Rationale:** This keeps module bugs and language runtime defects outside the host service address spaces. A language-level permission declaration cannot itself mint a kernel capability.

**Consequences:** Compiler, language semantics, memory model, module format and code-generation backend remain unresolved. The first interface contract should define service methods and capability semantics before language syntax is frozen.

## LUNA-ADR-011 — Secure boot, measured boot and update trust are separate controls

**Decision:** The boot chain uses signature verification for authorization, optional TPM measurement for evidence, and a separate freshness/rollback-protected update metadata chain. None substitutes for the others.

**Rationale:** UEFI authenticates EFI images against firmware policy; a later loader must authenticate the images it reads. TPM PCRs accumulate measurements but do not by themselves reject an image. TUF protects repository metadata freshness, delegation and targets; it does not replace platform boot verification.

**Consequences:** Define the loader signature format and key governance, measured-boot event layout, TPM policy, TUF roles and offline recovery. Do not implement a proprietary cryptographic protocol.

## LUNA-ADR-012 — DMA and device access are independent security boundaries

**Decision:** Device drivers run as isolated tasks with only assigned MMIO frames, IRQ capabilities, DMA pools and service endpoints. DMA-capable devices are treated as capable of bypassing CPU-side memory protection unless platform IOMMU/SMMU configuration proves otherwise.

**Rationale:** seL4 documentation warns that devices with DMA can access physical memory outside normal kernel capability checks if hardware/platform DMA assumptions are not met. Step 2's VirtIO DMA test did not validate IOMMU/SMMU isolation.

**Consequences:** Hardware support is a security decision, not only a driver availability decision. Platform selection must include interrupt controller, IOMMU/SMMU, DMA coherency, secure boot and firmware update capability.

## LUNA-ADR-013 — AArch64 is the first implementation target; QEMU is not hardware certification

**Decision:** Continue first with AArch64, QEMU ARM virt, seL4 EL2 as a development target. Do not claim a verified hardware product until a physical board and exact verified configuration are selected and tested.

**Rationale:** Step 2 established a reproducible build and QEMU boot. The seL4 QEMU ARM virt platform documentation explicitly classifies it as simulation-only and lists proofs as N/A. The verified AArch64 configuration list does not list QEMU ARM virt as a proof configuration.

**Consequences:** Step 4 should retain the QEMU target and separately choose one physical reference platform after checking DMA/IOMMU and verified-configuration support. x86_64 is deferred.

## LUNA-ADR-014 — Preserve Linux security work in a compatibility scope

**Decision:** Keep the old LunaOS Linux crates and ADRs intact as reusable policy algorithms, testing infrastructure and future Linux-guest security work. Do not treat them as the native LunaCore implementation.

**Rationale:** The existing pure Rust policy logic, fuzz targets and Linux live-kernel wrappers contain useful engineering. They rely on Linux primitives and cannot be reinterpreted as seL4 task confinement.

**Consequences:** Keep the ten existing Linux ADRs in their original document and explicitly annotate the scope when Linux integration begins. Do not silently delete or port their assumptions.

## LUNA-ADR-015 — Explicit scope exclusions for Step 3

**Decision:** Step 3 is documentation and architecture only. It does not implement a Linux guest, ORBIT integration, production key handoff, production authentication, custom GUI, package runtime or speculative kernel changes.

**Rationale:** The architecture must become one coherent contract before privileged subsystems are built.

**Consequences:** The next engineering milestone is a small, testable service-composition and capability-delegation prototype, not a broader OS integration sprint.

---

## Alternatives matrix

| Architecture | Security/authority model | Advantages | Costs and failure modes | Decision |
|---|---|---|---|---|
| seL4 + isolated native services | seL4 owns hardware; each service has task/CSpace/VSpace and explicit caps | Matches intended identity; no Linux kernel in TCB; policy is capability-based | Requires user-level drivers, storage, network, service manager and app lifecycle engineering | Baseline |
| seL4 + optional Linux VM | seL4 owns hardware; VMM manages guest; Linux operates on virtual devices | Reuses Linux ecosystem; GNOME/KDE compatibility; guest can be destroyed independently | VMM/device-model TCB, guest attack surface, separate update and data policy; guest root sees guest plaintext | Future optional path |
| Separate hypervisor plus seL4 and Linux | Third hypervisor owns hardware and partitions kernels | Possible in theory on chosen hardware | Adds another privileged kernel, boot chain, device model and proof/assurance burden; no current project code/spec | Rejected for baseline |
| GRUB starts sibling seL4 and Linux | No single runtime hardware owner in issue diagram | Superficially resembles two branches | Undefined memory/IRQ/DMA/device ownership; no VM boundary; boot/key order ambiguous | Rejected |
| Linux host + old ORBIT | Linux owns hardware; ORBIT uses namespaces/cgroups | Most code already exists | Contradicts native seL4 identity; Linux kernel stays in host TCB; old ORBIT not accepted for hostile workloads | Rejected as primary OS |

## Existing decisions preserved

The ten existing ADRs in docs/DECISIONS.md remain valid within their Linux compatibility scope:

- ADR-001 pure Rust policy and isolated unsafe Linux syscall boundary.
- ADR-002 strict architecture-specific Linux seccomp allowlists.
- ADR-003 Landlock ABI 5 fail-closed requirement.
- ADR-004/008 broker-proxied file handles for live revocation.
- ADR-005 exact host/port and IP-pinned network egress.
- ADR-006 no silent downgrade from microVM to container.
- ADR-007 SHA-256 Git object format in CI.
- ADR-009 openat2 descriptor pinning and fs-verity measurement.
- ADR-010 publisher key-ID and Linux peer process identity.

They are not replaced by seL4 capabilities. A Linux guest must separately satisfy them if that compatibility environment is shipped.
