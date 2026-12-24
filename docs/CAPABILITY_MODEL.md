# LunaCore Step 4 — capability model

**Runtime source:** `CAPINV`, `TASK_CREATED`, `FAULT_CONTAINED` and authority-reduction events emitted by the Step 4 root task and service.  
**Machine-readable artifact:** `capability-inventory.json` in the Step 4 Actions artifact.

## Child task domains

Every child has an independent 8-slot CNode (3 CNode size bits), a TCB, an ASID-assigned VSpace and a private IPC-buffer mapping. The TCB receives the CSpace/VSpace roots and IPC-buffer frame through TCB configuration.

| Task | Delegated child CSpace capabilities | Explicitly absent |
|---|---|---|
| Service | slot 1: receive-only request endpoint; slot 2: signal-only notification; slot 4: its own CNode; slot 5: 64 KiB Untyped pool; slot 6: endpoint retyped by the service | Root CNode/VSpace, bootstrap pool, device/IRQ caps, application capabilities |
| Authorized endpoint app | slot 1: send-only request endpoint, badge `0x201`, no grant | Endpoint receive, grant/grant-reply, service Untyped, canary frame, device/IRQ caps |
| Memory-read app | No service capability | Service canary mapping, service endpoint/pool, device/IRQ caps |
| Memory-write app | No service capability | Service canary mapping, service endpoint/pool, device/IRQ caps |
| Device app | No service capability | Device frame, device MMIO mapping, IRQ caps |
| Resource app | slot 4: its own CNode, used only as a destination CNode | Untyped at slot 5, service CNode, service pool, device/IRQ caps |

The canary frame is mapped into the service VSpace, not delegated as a frame capability. The service can access it through its private address space. The other applications use independent VSpaces without that mapping.

## Shared objects and rights

| Object | Root-side creation | Recipient and rights |
|---|---|---|
| Request endpoint | Bootstrap allocates one endpoint and mints role-specific copies | Service receives; application sends only with badge `0x201`; root sends health checks with badge `0x100` |
| Notification | Bootstrap allocates one notification | Service signals; bootstrap waits |
| Fault endpoint | Bootstrap allocates one endpoint | Bootstrap retains receive-only copy; each TCB receives an internal send-only, badged fault-handler capability |
| Service canary frame | Bootstrap allocates and maps into service VSpace | Mapping capability remains in bootstrap; no application mapping or frame cap |
| Bootstrap pool | Bootstrap retypes one 16 MiB Untyped object | Bootstrap only during construction; its capability is deleted after setup |
| Service pool | Bootstrap retypes a separate 64 KiB Untyped child | Service gets retype authority at slot 5; bootstrap source copy is deleted after delegation |
| Service allocation | Service retypes one endpoint from its 64 KiB pool | Service receives the new endpoint capability at slot 6 |

For the request endpoint, the service's capability is receive-only, the application capability is send-only and the root health capability is send-only. The endpoint does not grant the IPC grant right to the service or application. The badge identifies the sender path at receive time.

The resource application has a CNode capability to its *own* CSpace at slot 4, but no Untyped capability at slot 5. The retype attempt therefore fails during kernel capability lookup before an object can be allocated from the service pool.

## Bootstrap authority after setup

The bootstrap deletes every original boot Untyped capability after carving its bounded 16 MiB pool. After constructing the children it deletes that pool cap, the source request endpoint/notification/fault caps, ASIDControl, IRQControl, DomainSet and the BootInfo frame.

It intentionally retains:
- its own root CNode, VSpace and TCB;
- its own image frames and IPC buffer;
- the ASID pool while child VSpaces remain assigned;
- mapped child ELF frame capabilities and active page-table capabilities;
- IPC-buffer frame capabilities required to preserve their mappings;
- child TCB administration caps for fault suspension;
- the root health endpoint, notification waiter and fault receiver.

On the pinned ARM kernel, deleting the final mapped frame/page-table capability unmaps that mapping. The inventory therefore reports these as `retained_required`, not as authority that was removed.

## Inventory semantics

The JSON inventory is reconstructed from successful object creation, minting, delegation, cleanup, task creation and fault events. It is an event-sourced construction inventory, not a kernel-generated exhaustive dump of every CSpace slot; generic enumeration of all slots is not performed by this prototype.

A `root_cap_slot` or `source_cap_slot` identifies a CSpace slot used during construction. It is not a physical address or a global kernel object ID. A task's internal fault-handler capability is represented as a TCB relationship and is not exposed as an ordinary child CSpace slot.

Object-byte and pool-remaining values are code-side accounting counters. The bounds enforced by the kernel are the actual 16 MiB and 64 KiB Untyped capabilities.

See [ISOLATION_TESTS.md](ISOLATION_TESTS.md) for test semantics and [LUNACORE_BOOTSTRAP.md](LUNACORE_BOOTSTRAP.md) for lifecycle and authority caveats.
