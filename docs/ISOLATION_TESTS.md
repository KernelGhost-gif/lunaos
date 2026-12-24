# LunaCore Step 4 — positive and adversarial isolation tests

**Harness:** `scripts/lunacore-step4-build.sh`  
**Runtime:** pinned AArch64 seL4 17.0.0 image, QEMU `virt,virtualization=on`, Cortex-A57, two vCPUs, 2048 MiB, TCG.  
**Pass marker:** `LUNACORE_CAPABILITY_TESTS_PASSED`

The existing Step 2 build and positive/negative QEMU boots execute first and are preserved as the regression baseline. Step 4 then builds a separate Cargo workspace twice from clean target directories, compares the bootstrap and every child ELF hash, assembles a second boot image, starts QEMU and checks the serial log. The final marker alone is not sufficient: the independent checker must accept the expected tasks, badges, faults, service heartbeats and capability records.

## Test matrix

| Test | Operation | Expected kernel result | Runtime evidence |
|---|---|---|---|
| Authorized IPC | `app-endpoint` sends one message through child CSpace slot 1 | Service receives the expected message with badge `0x201` | `STEP4_SERVICE_REQUEST_OK`, notification acknowledgement, `TEST_PASS|name=authorized_ipc` |
| Unassigned endpoint | The same app invokes empty endpoint slot 3 | CapFault, label 1, badge 1282 | `FAULT_CONTAINED|name=unassigned_endpoint|badge=1282|label=1` |
| Private memory read | Separate app loads from service canary address `0x70000000` | VMFault, label 5, badge 1283 | `FAULT_CONTAINED|name=service_memory_read|badge=1283|label=5` |
| Private memory write | Separate app stores to `0x70000000` | VMFault, label 5, badge 1286 | `FAULT_CONTAINED|name=service_memory_write|badge=1286|label=5` |
| Device-address access | App loads from QEMU PL011 address `0x09000000` without a VSpace mapping | VMFault, label 5, badge 1284 | `FAULT_CONTAINED|name=device_address|badge=1284|label=5` |
| Resource allocation | App supplies its own CNode at slot 4 and attempts to retype from empty slot 5 | CapFault, label 1, badge 1285 | `FAULT_CONTAINED|name=service_resource_pool|badge=1285|label=1`; service counter remains one |

The read and write probes are separate TCBs so each attempt can be attributed to a distinct task. They contribute to the single `memory_isolation` test category.

## Fault handling

Each child TCB receives a kernel fault endpoint through TCB configuration. A temporary root-side sender capability is minted with a unique badge and the send right, passed to TCB configuration and deleted immediately afterward. The bootstrap retains the receive endpoint.

On a fault, the kernel delivers the fault IPC to the bootstrap endpoint. The bootstrap checks both the task badge and the fault label, suspends that task's TCB, records the result and continues. The final health request is sent to the service after every adversarial probe has faulted and been suspended. The checker requires the service heartbeat and stable service allocation accounting after those faults.

## Device-test limitation

The device probe attempts a real user-mode load at the address used for the QEMU PL011 device. The application VSpace has no mapping there and receives a VMFault. This validates an unmapped virtual-address boundary in the simulated system. It does **not** test IOMMU/SMMU enforcement, DMA, bus mastering, IRQ routing, malicious hardware or physical-device isolation. It must not be reported as a DMA or device-driver isolation proof.

## Resource accounting limitation

The service successfully retypes one endpoint from its 64 KiB Untyped pool and logs the one-allocation counter at startup and on each root heartbeat. The resource application has no Untyped capability in slot 5, so the kernel rejects its retype invocation at CSpace lookup. The post-fault heartbeat demonstrates that the service remains alive and its own allocation history is unchanged.

The service's remaining-byte figure is code-side accounting, not a kernel query of exact untyped free space. The hard boundary is the kernel-managed 64 KiB Untyped capability and the application's lack of authority to it.

## Checker acceptance requirements

The serial-log checker fails unless:
- exactly one Step 4 ready marker and one final marker appear;
- all six test categories pass;
- six distinct child task records have unique TCB, CNode and VSpace slots;
- five expected task faults have the right badges and labels, and each faulted task is suspended;
- the authorized request reaches the service and no unexpected operation is logged;
- the service verifies its canary, responds before and after the faults, and reports stable allocation accounting;
- the runtime inventory reports the endpoint rights, service pool, service allocation, retained frame/page-table caps and ASID pool;
- no application receives Untyped, IRQ, device-frame or ASID-pool authority;
- the root authority record discloses both removed construction capabilities and the required retained caps;
- QEMU reaches the final marker before the allowed interactive timeout.

The artifact set includes both boot images, all clean-build ELF outputs, binary hashes, the serial log, build-input/source hashes, the capability inventory, test report and SHA-256 checksums. A passing QEMU test is simulation evidence only.
