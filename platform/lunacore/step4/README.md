# LunaCore Step 4 — capability isolation prototype

This is a second AArch64 seL4 root-task image in a separate Cargo workspace. It does not replace or patch the original Step 2 Orbit/L4 image. The extended workflow runs the existing Step 2 clean-build, positive QEMU and negative QEMU checks first; only after that regression succeeds does it build and boot this prototype.

The workspace uses the exact `rust-sel4` Cargo lockfile and toolchain already pinned for Step 2. It follows the pinned upstream Rust `spawn-task` example to create six separate child TCBs, CSpaces and ASID-assigned VSpaces.

The child graph contains one service plus five probes:
- `app-endpoint`: one authorized, send-only request followed by an unassigned endpoint invocation.
- `app-memory-read` and `app-memory-write`: independent attempts to read and overwrite a service-private address.
- `app-device`: a user-mode load from the QEMU PL011 address, which is not mapped in the application VSpace.
- `app-resource`: an untyped retype attempt from an empty CSpace slot, using only its own CNode as the destination.

The service receives a receive-only request endpoint, a signal-only notification, its own CNode and a 64 KiB untyped allocation pool. It creates one endpoint from that pool and reports the allocation counter on startup and each health heartbeat. The application endpoint receives only the send-only, non-granting request capability with badge `0x201`.

Every child has a private ELF mapping and IPC buffer. Destination pages are zero-initialized before ELF bytes are copied; writable/executable overlaps are rejected; non-executable pages receive execute-never attributes. The service canary is mapped only in the service VSpace. The applications receive no service frame, untyped, device or IRQ capability.

The bootstrap deletes original boot untyped capabilities, its 16 MiB construction-pool capability, the temporary fault-endpoint slots, unused ASID/IRQ/domain controls and the BootInfo frame after setup. It intentionally retains the ASID pool, active mapped frame/page-table capabilities, IPC-buffer mapping caps, task TCB administration caps and the health/fault endpoints. These remaining authorities are disclosed in the runtime inventory and documents; this prototype does not claim complete root-task self-demotion.

The QEMU checker writes `capability-inventory.json` and `test-results.json`. A successful CI run is required before reporting the tests as passed. The device-address test is an unmapped user virtual-address test; it does not test DMA, IOMMU/SMMU, interrupts or physical hardware. This remains a simulation prototype, not a formally verified or production system.
