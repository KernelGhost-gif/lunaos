# LunaCore Step 4 — bootstrap and capability isolation

**Branch policy:** implemented directly on `main`; no feature branch is maintained for this prototype.  
**Base architecture:** Step 3 architecture baseline, now merged into `main`.  
**Kernel and toolchain:** seL4 17.0.0, AArch64 `qemu-arm-virt`, EL2, Cortex-A57, two vCPUs, 2048 MiB, QEMU 9.0.0 / TCG, `nightly-2026-10-28`.  
**Pinned source repositories:** `Neonwave175/Orbit@4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9`; `seL4/rust-sel4@f631577eb7def6fe6fb57fcaf7b8fd61bf144fcc`.

## Scope

Step 4 is a second boot image and a separate Cargo workspace under `platform/lunacore/step4/`. It does not alter the existing Step 2 root-task source or diagnostic overlay. The Step 2 reproducible build, positive VirtIO boot and negative missing-disk boot must pass before Step 4 is built and tested.

The prototype creates six independent child tasks:

| Task | Role |
|---|---|
| `luna-service` | Receives IPC, owns a private memory mapping, and allocates one endpoint from a bounded 64 KiB pool |
| `app-endpoint` | Sends one authorized request, then invokes an unassigned endpoint slot |
| `app-memory-read` | Attempts to read the service-private canary address |
| `app-memory-write` | Attempts to overwrite the service-private canary address |
| `app-device` | Loads from the QEMU PL011 address without a user mapping |
| `app-resource` | Attempts to retype from a CSpace slot with no Untyped capability |

Source implementation is not test evidence. The actual pass state is derived from the Step 4 GitHub Actions run, its serial log, its hash comparison and its machine-readable report.

## Bootstrap lifecycle

1. The initial task selects the largest non-device boot untyped region and retypes one 16 MiB child untyped object as the bounded construction pool.
2. It deletes all original boot untyped capabilities from its CSpace, including device untypeds. Subsequent task and memory objects are allocated only from the 16 MiB pool.
3. It allocates the shared request endpoint, service notification, fault endpoint, bounded service pool, child CNodes, TCBs, VSpaces, translation tables, ELF frames and IPC-buffer frames.
4. Each child receives a distinct CNode and an ASID-assigned VSpace. ELF destination pages are zero-initialized before segment data is copied. Pages that would be both writable and executable are rejected; non-executable mappings receive execute-never.
5. The service gets a receive-only request endpoint at child CSpace slot 1, a signal-only notification at slot 2, its own CNode at slot 4 and a 64 KiB untyped pool at slot 5.
6. The service-private canary frame is mapped into the service VSpace at `0x70000000`. The mapper reuses every page-table level already covering the service ELF and IPC-buffer footprint, then creates only the missing lower-level tables. The frame capability stays in the bootstrap CSpace to preserve the mapping; the service accesses the memory through its address space and does not need a frame cap in its CSpace.
7. The authorized app receives only a send-only, non-granting endpoint at slot 1 with badge `0x201`. It gets no receive right, grant right, service pool, canary mapping, device frame or IRQ capability.
8. The resource probe gets a capability to its own CNode at slot 4, but no Untyped capability at slot 5. It can specify a destination CNode, but it cannot allocate without an Untyped source capability.
9. Every TCB is configured with its child CSpace, VSpace, IPC buffer and a per-task fault endpoint. The fault endpoint capability is installed in the TCB's internal fault-handler slot; its temporary root-side sender slot is deleted immediately after successful TCB configuration.
10. After construction, the bootstrap deletes the 16 MiB pool capability, source endpoint/notification/fault caps, ASIDControl, IRQControl, DomainSet and BootInfo frame. It retains capabilities required to preserve the active address spaces and supervise task faults.

The Step 4 image emits exactly one `LUNACORE_READY` initialization marker and exactly one `LUNACORE_CAPABILITY_TESTS_PASSED` marker after the test sequence. The build script first requires the original Step 2 positive log to contain its own ready marker.

## Authority that remains

This is authority reduction, not complete root-task self-demotion.

- The initial task retains its root CNode, root VSpace, root TCB, image frames and IPC buffer.
- The ASID pool remains live because the child VSpaces are assigned from it.
- Exact mapped frame and page-table caps remain in the root CSpace. On the pinned ARM kernel, finalizing the last mapped frame/page-table capability unmaps the active mapping.
- IPC-buffer frame caps remain live so the TCB-configured buffer mappings continue to work.
- Child TCB administration caps remain in the root CSpace so the bootstrap can identify and suspend faulted tasks.
- The root retains a send-only health endpoint, notification wait capability and fault-receiver endpoint.

The service pool is a separate 64 KiB Untyped object. Its bootstrap source copy is deleted after the capability is minted to service CSpace slot 5. The service itself successfully retypes one endpoint into slot 6. The root's 16 MiB construction-pool capability and all original boot Untyped caps are removed.

A later supervisor/handoff milestone must move task administration and mapping-capability ownership to an appropriately narrow long-lived service. This prototype explicitly does not claim that the initial root task has become unprivileged.

## Allocation accounting

The root allocator enforces a maximum of 512 object allocations and tracks each object's physical size against the 16 MiB pool. The service has its own 64 KiB child Untyped object and records the successful endpoint allocation. Startup and heartbeat messages report its one-allocation count and code-side byte accounting before and after the resource-app denial.

Those counters are not a seL4 query of exact free bytes in an Untyped object. The enforced boundary is the actual child Untyped capability and the application's absence of an Untyped capability in slot 5.

## Source map

| Path | Responsibility |
|---|---|
| `platform/lunacore/step4/Cargo.toml` | Isolated root-task workspace |
| `platform/lunacore/step4/Cargo.lock` | Lockfile copied from the pinned rust-sel4 revision |
| `platform/lunacore/step4/child/Cargo.toml` | Child task runtime and six ELF targets |
| `platform/lunacore/step4/src/main.rs` | Bootstrap, capability delegation, task creation, fault monitor and inventory |
| `platform/lunacore/step4/src/object_allocator.rs` | Bounded Untyped pool and object accounting |
| `platform/lunacore/step4/src/child_vspace.rs` | Child VSpace, page-table, canary and ELF mappings |
| `platform/lunacore/step4/child/src/bin/` | Service and adversarial application binaries |
| `platform/lunacore/step4/scripts/check-step4-results.py` | Serial evidence checker and JSON inventory |
| `scripts/lunacore-step4-build.sh` | Two clean builds, hash comparison, boot ELF, QEMU and checker |
| `scripts/lunacore-step2-build-inner.sh` | Runs the unchanged Step 2 gate before Step 4 |
| `.github/workflows/lunacore-step2.yml` | Main-branch CI entry point and artifact upload |

## Evidence and limitations

**Implemented in source:** separate CSpaces/TCBs/VSpaces, per-task ASID assignment, bounded Untyped pool, receive-only/send-only endpoint delegation, service-owned allocation, task-specific IPC buffers, kernel fault endpoints, a private canary mapping, read/write/device/resource probes, explicit deletion of construction-only authority, active mapping-capability inventory and a serial test checker.

**Only verified when CI is green:** clean-build ELF hash equality, boot to the Step 4 task graph, positive IPC, expected CapFault/VMFault events, task suspension, service liveness after faults, and generated inventory/report artifacts.

**Not established here:** physical-board behavior, IOMMU/SMMU or DMA isolation, interrupt/device ownership, TPM or Secure Boot behavior, formal verification of the composed system, production ORBIT, scheduling budgets, task restart/reaping or production release assurance.

The pinned upstream implementation references are [the Rust spawn-task example](https://github.com/seL4/rust-sel4/tree/f631577eb7def6fe6fb57fcaf7b8fd61bf144fcc/crates/examples/root-task/spawn-task), [ARM object finalization](https://github.com/seL4/seL4/blob/62e345c240a15671484530b4e6e069ce266c28d7/src/arch/arm/64/object/objecttype.c) and [ARM VSpace mappings](https://github.com/seL4/seL4/blob/62e345c240a15671484530b4e6e069ce266c28d7/src/arch/arm/64/kernel/vspace.c).
