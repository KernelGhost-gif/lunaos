# LunaOS Component Boundaries

**Status:** Proposed boundary specification. No boundary in this document is implemented merely because it is specified.
**Architecture baseline:** [ARCHITECTURE_BASELINE.md](ARCHITECTURE_BASELINE.md)

## 1. Boundary rules

1. Every long-lived service is a separate seL4 task or a documented group of tasks sharing one authority domain.
2. Capabilities are the native authorization mechanism. Names, package IDs, usernames, policy booleans and TUI prompts are not capabilities.
3. A component receives only the object capabilities required for its role. No application receives the root CNode, global untyped memory, IRQ control, device untyped, arbitrary physical frame mappings, or global scheduling authority.
4. Policy evaluation and authority execution are separate. The policy evaluator may return a decision; only a narrowly scoped supervisor or broker may exercise the corresponding capability.
5. The default is no authority. Missing driver, unsupported IPC version, invalid manifest, unknown capability request, exhausted resource pool, or failed policy check means denial.
6. IPC contracts are typed, versioned, bounded, and explicit about capability transfer. No component accepts arbitrary shell commands or caller-supplied physical addresses.
7. Every service has an owner, restart/failure contract, audit event schema, and resource budget.
8. Every service that receives a device or DMA-capable resource has a separate threat review. DMA authority is not an ordinary application permission.
9. Native seL4 services do not inherit Linux process assumptions. Linux namespaces, cgroups, Landlock, SELinux, seccomp, pidfds and file descriptors belong to Linux guest-specific components only.
10. A GUI or TUI must not be trusted to enforce permission decisions. It renders decisions and requests changes; a service independently authenticates the requester and authorizes the operation.

## 2. Trust boundaries and process domains

~~~mermaid
flowchart TB
  subgraph TCB["Trusted computing base and security authorities"]
    Firmware["Firmware + Secure Boot policy"]
    Loader["Luna boot verifier / loader"]
    Kernel["seL4 kernel"]
    Bootstrap["Temporary LunaCore bootstrap"]
    Supervisor["ORBIT task supervisor"]
    VMM["Optional VMM (future only)"]
  end
  subgraph Priv["Privileged but isolated services"]
    Devices["Device-driver tasks"]
    Storage["Storage and filesystem tasks"]
    Network["Network stack and egress broker"]
    Package["LunaPM transaction service"]
    Audit["Audit and recovery service"]
  end
  subgraph Policy["Non-authoritative policy and client services"]
    Eval["ORBIT policy evaluator"]
    TUI["TUI / login / shell"]
    Compiler["Tell compiler (build time)"]
  end
  subgraph Untrusted["Untrusted workloads"]
    App1["Application A task"]
    App2["Application B task"]
    TellTask["Tell module task"]
    Guest["Optional Linux VM (future)"]
  end
  Firmware --> Loader --> Kernel --> Bootstrap
  Bootstrap --> Supervisor
  Bootstrap --> Devices
  Bootstrap --> Storage
  Bootstrap --> Network
  Bootstrap --> Package
  Bootstrap --> Audit
  TUI --> Eval
  Package --> Eval
  Eval --> Supervisor
  Supervisor --> App1
  Supervisor --> App2
  Supervisor --> TellTask
  App1 --> Storage
  App2 --> Network
  TUI --> Package
  Supervisor -. future VM control .-> VMM
  VMM --> Guest
~~~

TCB means code or configuration whose compromise can subvert a security objective for the host or a protected domain. The TCB is intentionally smaller than the full operating system. A service may be privileged without being allowed to bypass every other service.

## 3. Component inventory

| Component | Execution location | Role | Required authority | TCB status |
|---|---|---|---|---|
| Firmware / platform root | ROM and UEFI firmware | Initialize hardware, authenticate EFI images, establish platform boot state | Hardware, boot variables and firmware update controls | TCB assumption; outside LunaOS control |
| Luna boot verifier / loader | Trusted pre-kernel boot stage | Authenticate exact kernel and initial system bundle, measure boot events, pass verified images to seL4 | Read boot image, verification keys, measurement interface | TCB |
| seL4 kernel | EL2 on selected platform | Kernel object operations, memory mappings, scheduling, IPC, interrupts and virtualization primitives | Hardware CPU/MMU/interrupt authority | Kernel TCB under selected configuration |
| LunaCore bootstrap | Initial root task, then restricted | Validate config, allocate service objects, delegate capabilities, start service graph | Initial BootInfo, root CNode, untyped memory, device resources, IRQ control and relevant TCB control initially | TCB during bootstrap; must reduce authority after handoff |
| ORBIT supervisor | Dedicated seL4 task | Construct/stop/reap application tasks, delegate app-specific capabilities, enforce budgets | Dedicated app-object pool, app CNode pool, TCB/VSpace creation authority, bounded scheduling controls, limited service endpoints | TCB for app isolation |
| ORBIT policy evaluator | Separate task or isolated no-authority policy process | Validate manifests, requested grants and policy rules | Read-only policy inputs and reply endpoint only | Not intended as TCB; cannot mint or exercise capabilities |
| ORBIT resource brokers | Separate services per resource class | Convert authorized requests into narrow endpoints/capabilities or denial | Only the resource store, device, session or namespace controlled by that broker | Each broker is TCB for its resource |
| Device-driver task | Separate task per driver or tightly coupled device family | Device MMIO, interrupts, DMA and hardware protocol | Only assigned device frames, IRQ cap, DMA pool and a narrow service endpoint | TCB for that device and DMA pool |
| Storage service | Block device and filesystem service tasks | Block scheduling, filesystem namespace, data namespace and app handles | Block device endpoint, filesystem memory pool, per-volume state and client-facing endpoints | TCB for storage integrity/confidentiality |
| Network stack | Separate task(s) | Ethernet/IP/TCP/UDP/DNS and connection lifecycle | NIC service endpoint, stack state, buffers and packet queues | TCB for host network isolation |
| Network broker | Separate policy/control task | Create authorized connection endpoints and apply egress policy | Policy state, network-stack request endpoint and app identity mapping | TCB for network authorization |
| LunaPM verifier | Unprivileged task or isolated parser | Validate TUF metadata, publisher identity, artifact digest and dependency graph | Read-only repository/data; trusted root metadata | Not TCB if no install authority |
| LunaPM transaction service | Separate service | Stage package files and perform atomic package-store transactions | Scoped package-store write capability, package verification endpoint and updater endpoint | TCB for package-store integrity |
| System updater / boot-state service | Separate service | Activate boot slots, maintain anti-rollback state and recovery metadata | Boot-state store, signed bundle verifier and narrowly defined firmware/TPM interfaces | TCB for update/recovery |
| Audit service | Separate service | Append security-relevant events, retain bounded records and export diagnostics | Append-only event endpoint and bounded storage allocation | TCB for audit integrity; not an authorization authority |
| TUI / login / shell | Unprivileged session task(s) | User input, session management, shell, status and diagnostics | Console endpoint, authenticated session endpoint and explicitly requested services | Not TCB |
| Tell compiler | Development host initially; later signed build service if desired | Compile source to a module artifact and manifest | Source tree and output directory only | Not runtime TCB; build integrity is a supply-chain concern |
| Tell module | Separate seL4 task | Module implementation | Own task objects and explicitly delegated endpoint capabilities | Untrusted workload by default |
| Optional Linux VMM | Separate seL4 task(s), future | Create and manage VM state and virtual devices | Guest RAM, vCPU state, virtual interrupt and device-model resources | TCB for guest isolation |
| Optional Linux guest | VM guest, future | Compatibility desktop and Linux applications | Only assigned virtual RAM, vCPU, vDisk and vNIC | Not host TCB; guest kernel remains trusted by guest apps only |
| Linux-native ORBIT (KernelGhost-gif/orbit) | Inside optional Linux guest only | Guest-local container runtime/orchestration, if later accepted | Guest Linux namespace/cgroup/container privileges | Not LunaCore TCB; host sees guest as one VM |
| Swift Satilite prototype (Neonwave175/Orbit/Satilite) | Linux process, prototype only | Early container/rootfs namespace experiment | Linux namespace/mount/cgroup privileges; host network currently shared by default | Not a seL4 component and not accepted as a production boundary |

The word “supervisor” must refer to a specific process and authority set. Avoid a single vague “security manager” with every device, filesystem, package and VM capability.

## 4. Capability ownership and delegation matrix

This table defines the intended authority. It is a design contract, not a claim that the current initial task has already been partitioned this way.

| Resource / capability class | Bootstrap, before delegation | ORBIT supervisor | Policy evaluator | Driver | Storage / filesystem | Network broker / stack | LunaPM transaction | TUI | App / Tell task |
|---|---|---|---|---|---|---|---|---|---|
| Initial root CNode | Yes, temporarily | No root CNode; only dedicated sub-CNodes | No | No | No | No | No | No | No |
| Global untyped memory | Yes, initially | Only bounded app object pool | No | Only assigned DMA/device pool if required | Only assigned pool | Only assigned buffers | No | No | No |
| TCB/VSpace/CNode creation | Initial construction | Only within app pool | No | No | No | No | No | No | Own objects only |
| IRQ control | Initial allocation only | No global IRQ authority | No | Specific IRQ cap only | No direct IRQ control | No direct IRQ control | No | No | No |
| Device untyped / MMIO | Initial inventory | No | No | Only assigned MMIO frames | Via storage service endpoint | Via network service endpoint | No | No | No |
| Physical DMA buffers | Initial inventory | No raw DMA | No | Device-specific pool | Only if storage driver owns it | Only if NIC stack owns it | No | No | No |
| Scheduling control | Initial | Only app budget controls within documented range | No | Own task only | Own task only | Own task only | Own task only | Own task only | No authority over other tasks |
| Storage namespace | Initial setup only | No raw block device | Read manifest metadata only | Driver interface only | Own service authority | No | Scoped package-store write for transaction | User-selected service endpoint | Explicit file/volume handles only |
| Network | Initial setup only | No raw NIC | No | Driver service only | No | Stack and broker authority | No | Status/request endpoint | No network by default; scoped connection endpoints |
| Boot-state / secure-update authority | Initial setup only | No | Read-only verification request | No | Read-only where required | No | Package store only | Request endpoint | No |
| TPM or platform measurement API | Initial trusted stage only | No direct key release | No | No | Through key broker only | No | Update service request only | Status only | No |

### Delegation rules

- The bootstrap constructs child CSpaces and passes only selected capabilities. It does not pass its own root CNode or an untyped cap from which a child could recreate unrelated authority.
- Each application object pool is partitioned by instance or resource quota. One app cannot allocate objects for, address or delete another app’s resources.
- An app never receives device untyped. Device frames are mapped by a driver task and exposed through a narrow request/response endpoint.
- A DMA-capable driver is trusted for its device. The platform must use a supported IOMMU/SMMU configuration where available, or constrain the hardware and DMA buffers sufficiently for the device threat model. Step 2 did not validate DMA isolation.
- A file selection grants one object or a service-side handle, not a parent directory or raw block device.
- No component can ask the TUI to “approve” itself. User intent is carried to an authorization service, which independently checks caller identity, policy and intended resource.
- Capability revocation is object-specific. When a broker must revoke a live resource, it must retain control of the underlying object and mediate the operation; deleting a capability in another task’s CSpace is not a general revocation of a copied capability.

## 5. Interfaces and IPC contracts

### Service contract envelope

Every service request is an IPC message with these logical fields:

| Field | Purpose |
|---|---|
| Interface ID and major/minor version | Select a stable service contract |
| Operation ID | Select a single typed operation; no generic command execution |
| Request ID | Correlate reply, timeout, cancellation and audit event |
| Caller identity | Service-assigned app/session/task identity, verified against endpoint/caller capability |
| Resource handle | Opaque service object ID or a deliberately transferred capability |
| Bounded payload | Length-limited typed data; no arbitrary pointers or physical addresses |
| Transferred capabilities | Optional explicit object authority; documented count, rights and lifetime |
| Deadline / budget | Bound service work and protect liveness |
| Reply status | Success, denial, unsupported version, exhausted quota, unavailable or internal fault |

This envelope is a logical requirement, not a committed binary wire format. The first implementation should use seL4 endpoints and typed message registers, with shared memory only for bulk transfers and only after explicit frame capabilities and bounds are agreed.

### IPC rules

- Authenticate the caller by the capability on the receiving endpoint and, where useful, a service-side identity record. Never trust an app-supplied app ID string by itself.
- Reject unknown major versions and unknown operations. Minor-version extension must be backward compatible and explicitly negotiated.
- Cap message size, transferred-capability count, outstanding requests and concurrent sessions.
- Avoid unbounded synchronous call chains among core services. Use explicit deadlines, cancellation and supervised restart behavior.
- A notification or endpoint is a capability. The receiver’s CSpace controls who can send.
- Shared memory is an optimization, not an authority shortcut. Every shared frame has an owner, mapping rights, cache/coherency rules, length and lifetime.
- Log grants, denials, package activation, task start/stop, resource revocation and service faults without writing secrets or full user document contents to the audit stream.

### Required service interfaces

| Interface | Caller | Provider | Must not expose |
|---|---|---|---|
| AppLaunch | TUI, LunaPM, service orchestrator | ORBIT supervisor | Arbitrary shell command, caller-selected physical address, raw TCB cap |
| PolicyQuery | ORBIT supervisor, LunaPM | Policy evaluator | Capability-mint operation |
| StorageOpen | ORBIT supervisor, user-facing services | Filesystem service | Host block device, unrestricted global root namespace |
| NetworkConnect | ORBIT supervisor/app | Network broker | Raw NIC, interface administration, host-wide route control |
| DeviceRequest | App / service | Device-specific broker | General /dev equivalent or device untyped |
| PackageStage | LunaPM verifier | Package transaction service | Arbitrary post-install root script |
| BootUpdate | System updater | Boot-state service | Arbitrary firmware variable write or unsigned image activation |
| AuditAppend | Trusted services | Audit service | Delete/overwrite of prior records |
| SessionConsole | TUI/login | Console and session services | Privileged policy write |
| VmLifecycle | Future host manager | VMM | Guest direct hardware access or host root CSpace |

## 6. Component-specific boundary requirements

### 6.1 LunaCore and bootstrap

- Split immutable image verification, object allocation, service launch and policy from console interaction.
- Parse the platform and system manifest before constructing services. The manifest names service binaries, interface versions, object-pool sizes, memory budgets, scheduling budgets and capability routes.
- Validate that each child receives only the expected CNode slots, endpoints, frames and scheduling authority.
- Store a machine-readable capability manifest with every release and compare it against an audit dump or generated boot record.
- Restrict/revoke the bootstrap’s broad initial capabilities after delegation. Any retained capability must have a named purpose and an expiry/recovery policy.
- Do not run untrusted package code in the root task or during initialization.

### 6.2 ORBIT supervisor

- Implement only the object-allocation and lifecycle operations required for app tasks.
- Do not own device drivers, filesystem internals, package repository keys or raw network hardware.
- Do not accept a manifest that can expand the supervisor’s own capability set.
- Allocate app memory, CNodes, TCBs, endpoints and scheduling contexts from preassigned pools with per-app budgets.
- Start an app only when every required broker handle is available and policy approval is valid.
- On a construction failure, destroy partially created objects and do not start the task.
- On app fault/exit, stop/reap the task, revoke broker channels, reclaim object-pool allocations and record the outcome.
- Its own restart state and recovery path must not require handing full boot authority to an application.

### 6.3 Policy evaluator

- Keep deterministic parsing and policy evaluation separate from capability transfer.
- Validate publisher identity, package digest, ABI, declared service endpoints and requested resources.
- Use signed policy/manifest data; reject ambiguous duplicate or unknown fields.
- Apply default-deny. An unsupported permission is a denial, not a warning.
- No capability to create TCBs, map physical frames, or control device IRQs.

### 6.4 Device drivers

- One driver or tightly coupled device family per authority domain. The driver gets only its device MMIO, IRQ, DMA pool and necessary service endpoint.
- A driver that can DMA is part of the trusted boundary for its device. An IOMMU/SMMU and platform configuration can reduce its authority only after they are configured and tested.
- The driver exposes logical operations, not register addresses, to consumers.
- Reset, timeout, malformed device response, interrupt storm, queue exhaustion and removal faults have defined bounded failure behavior.
- A compromised driver must not have capabilities to reconfigure another device or inspect application memory.

### 6.5 Storage and filesystem

- Separate block-driver authority from filesystem namespace and app-visible file handles.
- Filesystem service owns metadata and namespace state; app tasks get scoped handles.
- The package transaction service writes only to its staging and package-store namespaces.
- Per-app writable state is separate by identity; default read-only package and system content.
- A service crash during a write must leave a recoverable transaction or a clearly marked corrupted volume; do not report a partial install as success.
- A future encryption service should keep volume keys out of the TUI, compiler, app tasks and ordinary package hooks.

### 6.6 Network

- Keep NIC driver, protocol stack and policy broker separately reviewable.
- Applications request a connection or service endpoint, not the ability to reconfigure the network stack.
- Default deny for app network access; grants bind to app identity, protocol, destination, port, and lifetime.
- DNS validation and socket destination must be one policy decision. Avoid a separate hostname check followed by a new unpinned resolution.
- Network broker crash closes or disables new connections; it does not reopen host-wide networking.

### 6.7 LunaPM and updater

- Manifest parsing and signature verification do not receive filesystem write or boot-state authority.
- The transaction service receives a scoped write capability to staging/package-store directories, not the entire system root.
- Install/remove/upgrade uses a transaction journal, content digests and atomic activation.
- Package code is never executed as a privileged post-install hook. Required service setup is declarative and handled by typed privileged services.
- System bundle update is distinct from app package update and requires boot-state/rollback authorization.

### 6.8 Tell

- Compile modules outside the runtime privileged domain. Treat compiler output as untrusted until signed and verified.
- A Tell module runs as a task with its own CSpace/VSpace and memory/resource quota.
- Modules communicate using a versioned typed IPC contract and explicit transferred capabilities.
- No raw kernel capability is derivable from a language-level “permission” string. The loader and ORBIT supervisor translate signed declarations into real caps after independent policy checks.
- No in-process plugin ABI for ORBIT supervisor, driver, storage, network or package services.
- Language syntax, type system, memory model, compiler and initial runtime are not yet specified.

### 6.9 TUI and optional GUI

- TUI and UI processes are ordinary clients, not authorities.
- A TUI can display why a launch was denied and submit a new user grant request. It cannot write policy directly.
- Console input/output is accessed through a console broker, not by apps mapping UART MMIO.
- GNOME/KDE is considered only as a future optional Linux guest environment or another separately reviewed compatibility bundle. No custom Qt shell is a required host service.
- Accessibility, login and session switching are separate contracts; desktop UI cannot bypass task launch or resource brokers.

### 6.10 Optional Linux guest

- Only the VMM has VM-control capabilities. It owns guest memory, vCPU state and virtual-device lifecycle.
- Guest receives only virtual block/network/console devices and its assigned memory.
- No physical device capability, TPM sealing key, ORBIT host supervisor endpoint or root CNode is passed into the guest.
- Host storage and network services mediate virtual device backing.
- A guest compromise can access guest plaintext, not host or other guest resources.
- KernelGhost-gif/orbit may be evaluated as a guest-local container runtime. It must not be elevated to an seL4 host service.

## 7. Failure behavior matrix

| Failure | Required behavior | Forbidden fallback |
|---|---|---|
| Invalid system manifest or signature | Stop boot in authenticated recovery mode; record error | Boot unverified image |
| Bootstrap cannot construct a core service | Do not expose the TUI as a healthy system; stop or enter recovery | Continue with missing enforcement service |
| ORBIT supervisor unavailable | Deny new untrusted app launches; preserve existing app state only if broker safety is known | Launch apps directly from TUI |
| Policy evaluator unavailable | Deny new grants/launches | Assume allow |
| Storage service unavailable | Deny data/package operations; preserve immutable core services if safe | Mount raw block device into app |
| Network broker unavailable | No new outbound app connections | Give apps direct NIC access |
| Package verification fails | Reject package, discard staging transaction | Execute hooks to “repair” package |
| Tell ABI mismatch | Reject module before start | Load module into host service |
| Driver reset or malformed device input | Quiesce/contain driver, revoke service endpoints, report degraded state | Give application direct MMIO access |
| Guest VMM fails (future) | Pause/destroy guest and reclaim assigned objects | Reboot host into sibling Linux kernel |
| Audit storage full | Apply explicit bounded policy; prioritize security events and expose degraded status | Silently claim audit completeness |

## 8. Repository and license boundaries

The issue says LunaCore and ORBIT remain together initially while Linux-specific modifications remain separate. That is a temporary repository organization, not permission to merge different execution models.

Recommended ownership boundaries:

- KernelGhost-gif/lunaos: seL4/LunaCore, native ORBIT service contracts, boot integration, LunaPM interface specification, Tell interface specification, system composition and TUI-first bootstrap.
- KernelGhost-gif/orbit: retain as a separately versioned Linux-native runtime; consider it for an optional Linux guest only after review.
- Neonwave175/Orbit: upstream seL4 root-task experiment and separate Swift Satilite prototype. Its source should be pinned and moved only after licensing and source ownership are clarified. Do not combine its Swift Linux experiment with the seL4 code.
- Neonwave175/Luna: experimental Python recipe manager; use as prior art for UX and package registration only, not as a privileged service.
- KernelGhost-gif/lunaos-desktop: pause as a custom shell priority. Optional desktop work should follow the Linux guest decision.

License facts are not fully reconciled. Neonwave175/Orbit L4 Cargo.toml says GPL-3.0-only. Satilite's Package.swift contains no license declaration. Issue #1 describes the Linux part as GPLv2, but the repository does not provide enough license evidence to confirm that assertion. KernelGhost-gif/orbit declares GPL-3.0-only. Do not combine, vendor or redistribute until each subtree’s license and provenance is confirmed.

## 9. Verification required before accepting boundaries

A component boundary is accepted only after:

- Generated/system capability maps match the declared manifest.
- Negative tests show unauthorized cap, endpoint, frame, IRQ and scheduling operations fail.
- The app-launch supervisor cannot access raw device authority or package signing private keys.
- The policy evaluator cannot create tasks or mint capabilities.
- App-to-app IPC, memory and storage isolation tests pass.
- Broker crash, restart and resource revocation are tested.
- DMA-capable device assumptions are documented and hardware/IOMMU tests exist.
- Resource exhaustion cannot cause unbounded allocation or deadlock in a privileged service.
- Audit records identify the actor, operation, policy decision, object identity and result without recording secrets.
- Physical-platform tests cover the exact hardware/kernel configuration claimed by a release.

The Step 2 QEMU result is a boot milestone only. It does not satisfy the capability delegation, application isolation, broker or physical DMA acceptance requirements.
