#![no_std]
#![no_main]
#[path = "../runtime.rs"]
mod runtime;

const REQUEST_LABEL: sel4::Word = 0x51;
const HEARTBEAT_LABEL: sel4::Word = 0x52;
const REQUEST_VALUE: sel4::Word = 0x4150_505f_4f4b;
const HEARTBEAT_VALUE: sel4::Word = 0x4842_5f4f_4b;
const SERVICE_POOL_BYTES: usize = 64 * 1024;

fn main() -> ! {
    let canary_ptr = 0x7000_0000usize as *mut usize;
    unsafe { core::ptr::write_volatile(canary_ptr, 0x4c55_4e41_4341_4e59) };
    let observed = unsafe { core::ptr::read_volatile(canary_ptr as *const usize) };
    if observed != 0x4c55_4e41_4341_4e59 {
        sel4::debug_println!("STEP4_SERVICE_CANARY_FAIL|value={:#x}", observed);
        loop {
            sel4::r#yield();
        }
    }
    sel4::debug_println!("STEP4_SERVICE_CANARY_OK|value={:#x}", observed);

    // Slot 5 contains only this service's 64 KiB untyped object. The successful
    // endpoint retype is the baseline allocation that the app probe must not alter.
    let pool = sel4::cap::Untyped::from_bits(5);
    let destination = sel4::cap::CNode::from_bits(4).absolute_cptr_for_self();
    let mut allocations = 0usize;
    pool.untyped_retype(
        &sel4::ObjectBlueprint::Endpoint,
        &destination,
        6,
        1,
    )
    .expect("service-owned bounded allocation failed");
    allocations += 1;
    sel4::debug_println!(
        "CAPINV|id=service-allocated-endpoint|type=Endpoint|owner=service|recipient=service|child_slot=6|rights=all|purpose=successful retype from service pool|state=retained"
    );
    let allocation_bytes = 1usize << sel4::ObjectBlueprint::Endpoint.physical_size_bits();
    log_pool_accounting("initial", allocations, allocation_bytes);

    let endpoint = sel4::cap::Endpoint::from_bits(1);
    let notify_root = sel4::cap::Notification::from_bits(2);

    loop {
        let (info, badge) = endpoint.recv(());
        if info.extra_caps() != 0 || info.length() != 1 {
            sel4::debug_println!(
                "STEP4_SERVICE_REJECTED|label={}|extra_caps={}|length={}",
                info.label(),
                info.extra_caps(),
                info.length()
            );
            continue;
        }
        let value = sel4::with_ipc_buffer(|buffer| buffer.msg_regs()[0]);

        if info.label() == REQUEST_LABEL && badge == 0x201 && value == REQUEST_VALUE {
            sel4::debug_println!(
                "STEP4_SERVICE_REQUEST_OK|badge={}|value={:#x}",
                badge,
                value
            );
            notify_root.signal();
        } else if info.label() == HEARTBEAT_LABEL && badge == 0x100 && value == HEARTBEAT_VALUE {
            sel4::debug_println!(
                "STEP4_SERVICE_HEARTBEAT_OK|badge={}|value={:#x}",
                badge,
                value
            );
            log_pool_accounting("heartbeat", allocations, allocation_bytes);
            notify_root.signal();
        } else {
            sel4::debug_println!(
                "STEP4_SERVICE_UNEXPECTED|badge={}|label={}|value={:#x}",
                badge,
                info.label(),
                value
            );
        }
    }
}

fn log_pool_accounting(phase: &str, allocations: usize, allocation_bytes: usize) {
    sel4::debug_println!(
        "STEP4_SERVICE_POOL_ACCOUNTING|phase={}|pool_bytes={}|allocations={}|allocated_bytes={}|remaining_accounted_bytes={}",
        phase,
        SERVICE_POOL_BYTES,
        allocations,
        allocation_bytes,
        SERVICE_POOL_BYTES - allocation_bytes
    );
}
