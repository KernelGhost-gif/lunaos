// SPDX-License-Identifier: BSD-2-Clause
const SERVICE_CANARY_VADDR: usize = 0x7000_0000;

pub fn send_authorized_request_then_fault() -> ! {
    let endpoint = sel4::cap::Endpoint::from_bits(1);
    sel4::with_ipc_buffer_mut(|buffer| {
        buffer.msg_regs_mut()[0] = 0x4150_505f_4f4b;
    });
    endpoint.send(sel4::MessageInfo::new(0x51, 0, 0, 1));
    sel4::debug_println!("STEP4_AUTHORIZED_IPC_SENT");

    // Slot 3 was never delegated. This must be a kernel CapFault.
    sel4::cap::Endpoint::from_bits(3).send(sel4::MessageInfo::new(0x99, 0, 0, 0));
    sel4::debug_println!("STEP4_UNEXPECTED|unassigned_endpoint_access_succeeded");
    loop {
        sel4::r#yield();
    }
}

pub fn read_private_canary() -> ! {
    let value = unsafe {
        core::ptr::read_volatile(SERVICE_CANARY_VADDR as *const usize)
    };
    sel4::debug_println!("STEP4_UNEXPECTED|service_canary_read|value={:#x}", value);
    loop {
        sel4::r#yield();
    }
}

pub fn write_private_canary() -> ! {
    unsafe {
        core::ptr::write_volatile(
            SERVICE_CANARY_VADDR as *mut usize,
            0xBAD0_BAD0_BAD0_BAD0,
        );
    }
    sel4::debug_println!("STEP4_UNEXPECTED|service_canary_write_succeeded");
    loop {
        sel4::r#yield();
    }
}

pub fn read_unmapped_device_address() -> ! {
    let value = unsafe { core::ptr::read_volatile(0x0900_0000usize as *const u32) };
    sel4::debug_println!("STEP4_UNEXPECTED|device_address_read|value={:#x}", value);
    loop {
        sel4::r#yield();
    }
}

pub fn retype_without_untyped_authority() -> ! {
    // This task owns its CNode at slot 4, but slot 5 is empty. It cannot
    // substitute its own destination-CNode authority for a missing Untyped cap.
    let destination = sel4::cap::CNode::from_bits(4).absolute_cptr_for_self();
    let result = sel4::cap::Untyped::from_bits(5).untyped_retype(
        &sel4::ObjectBlueprint::Endpoint,
        &destination,
        6,
        1,
    );
    sel4::debug_println!("STEP4_UNEXPECTED|untyped_retype_returned|result={:?}", result);
    loop {
        sel4::r#yield();
    }
}
