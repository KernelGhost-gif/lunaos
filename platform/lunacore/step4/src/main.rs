#![no_std]
#![no_main]
#![allow(clippy::useless_conversion)]

extern crate alloc;

use core::ptr;

use object::{File, Object};
use sel4_root_task::{Never, root_task};

mod child_vspace;
mod object_allocator;

use child_vspace::{create_child_vspace, map_service_canary};
use object_allocator::{ObjectAllocator, POOL_BYTES};

const SERVICE_ELF: &[u8] = include_bytes!(env!("CHILD_SERVICE_ELF"));
const APP_ENDPOINT_ELF: &[u8] = include_bytes!(env!("CHILD_APP_ENDPOINT_ELF"));
const APP_MEMORY_READ_ELF: &[u8] = include_bytes!(env!("CHILD_APP_MEMORY_READ_ELF"));
const APP_MEMORY_WRITE_ELF: &[u8] = include_bytes!(env!("CHILD_APP_MEMORY_WRITE_ELF"));
const APP_DEVICE_ELF: &[u8] = include_bytes!(env!("CHILD_APP_DEVICE_ELF"));
const APP_RESOURCE_ELF: &[u8] = include_bytes!(env!("CHILD_APP_RESOURCE_ELF"));

const CSPACE_SIZE_BITS: usize = 3;
const CANARY_VADDR: usize = 0x7000_0000;
const CAP_FAULT_LABEL: sel4::Word = 1;
const VM_FAULT_LABEL: sel4::Word = 5;
const SERVICE_POOL_SIZE_BITS: usize = 16;
const HEARTBEAT_LABEL: sel4::Word = 0x52;
const HEARTBEAT_VALUE: sel4::Word = 0x4842_5f4f_4b;

#[derive(Clone, Copy)]
struct TaskRecord {
    role: &'static str,
    badge: sel4::Word,
    tcb: sel4::cap::Tcb,
    tcb_slot: usize,
}

#[root_task(heap_size = 1024 * 1024)]
fn main(bootinfo: &sel4::BootInfoPtr) -> sel4::Result<Never> {
    sel4::debug_println!("STEP4_BOOTSTRAP_BEGIN|arch=aarch64|sel4=17.0.0");
    sel4::debug_println!(
        "STEP4_ROLE|bootstrap=initial-thread|service=separate-TCB|apps=separate-TCBs"
    );

    let image_frames_start = bootinfo.user_image_frames().start();
    let image_frames_end = bootinfo.user_image_frames().end();

    let mut allocator = ObjectAllocator::new(bootinfo);
    let pool_slot = allocator.pool_slot();
    let free_page_addr = init_free_page_addr(bootinfo);
    sel4::debug_println!("LUNACORE_READY");

    let request_endpoint_source =
        allocator.allocate_fixed_sized::<sel4::cap_type::Endpoint>();
    let request_endpoint_source_slot = request_endpoint_source.bits() as usize;
    let root_health_send_slot = mint_root(
        &mut allocator,
        request_endpoint_source,
        sel4::CapRights::write_only(),
        0x100,
    );

    let notification_source =
        allocator.allocate_fixed_sized::<sel4::cap_type::Notification>();
    let root_notification_wait_slot = mint_root(
        &mut allocator,
        notification_source,
        sel4::CapRights::read_only(),
        0,
    );

    let fault_endpoint_source =
        allocator.allocate_fixed_sized::<sel4::cap_type::Endpoint>();
    let root_fault_receive_slot = mint_root(
        &mut allocator,
        fault_endpoint_source,
        sel4::CapRights::read_only(),
        0,
    );

    let service_pool = allocator
        .allocate_variable_sized::<sel4::cap_type::Untyped>(SERVICE_POOL_SIZE_BITS);

    let asid_pool = sel4::init_thread::slot::ASID_POOL.cap();
    let caller_vspace = sel4::init_thread::slot::VSPACE.cap();

    let service_image = File::parse(SERVICE_ELF).expect("invalid service ELF");
    let app_endpoint_image =
        File::parse(APP_ENDPOINT_ELF).expect("invalid endpoint probe ELF");
    let app_memory_read_image =
        File::parse(APP_MEMORY_READ_ELF).expect("invalid memory-read probe ELF");
    let app_memory_write_image =
        File::parse(APP_MEMORY_WRITE_ELF).expect("invalid memory-write probe ELF");
    let app_device_image =
        File::parse(APP_DEVICE_ELF).expect("invalid device-address probe ELF");
    let app_resource_image =
        File::parse(APP_RESOURCE_ELF).expect("invalid resource-allocation probe ELF");

    let _service = spawn_task(
        &mut allocator,
        &service_image,
        caller_vspace,
        asid_pool,
        free_page_addr,
        fault_endpoint_source,
        0x501,
        Some((
            request_endpoint_source,
            sel4::CapRights::read_only(),
            0,
        )),
        Some(notification_source),
        Some(service_pool),
        true,
        true,
        true,
    );

    let app_endpoint = spawn_task(
        &mut allocator,
        &app_endpoint_image,
        caller_vspace,
        asid_pool,
        free_page_addr,
        fault_endpoint_source,
        0x502,
        Some((
            request_endpoint_source,
            sel4::CapRights::write_only(),
            0x201,
        )),
        None,
        None,
        false,
        false,
        false,
    );

    let app_memory_read = spawn_task(
        &mut allocator,
        &app_memory_read_image,
        caller_vspace,
        asid_pool,
        free_page_addr,
        fault_endpoint_source,
        0x503,
        None,
        None,
        None,
        false,
        false,
        false,
    );

    let app_memory_write = spawn_task(
        &mut allocator,
        &app_memory_write_image,
        caller_vspace,
        asid_pool,
        free_page_addr,
        fault_endpoint_source,
        0x506,
        None,
        None,
        None,
        false,
        false,
        false,
    );

    let app_device = spawn_task(
        &mut allocator,
        &app_device_image,
        caller_vspace,
        asid_pool,
        free_page_addr,
        fault_endpoint_source,
        0x504,
        None,
        None,
        None,
        false,
        false,
        false,
    );

    let app_resource = spawn_task(
        &mut allocator,
        &app_resource_image,
        caller_vspace,
        asid_pool,
        free_page_addr,
        fault_endpoint_source,
        0x505,
        None,
        None,
        None,
        false,
        true,
        false,
    );

    let root_pool_objects = allocator.allocated_objects();
    let root_pool_bytes = allocator.allocated_bytes();
    let retained_frame_caps = allocator.retained_frame_caps();
    let retained_page_table_caps = allocator.retained_page_table_caps();

    // The service pool copy has already been delegated, and every task's
    // TCB/CSpace/VSpace is configured. Remove the root's construction pool.
    allocator.release_pool();
    allocator.delete_cap(request_endpoint_source);
    allocator.delete_cap(notification_source);
    allocator.delete_cap(fault_endpoint_source);
    drop(allocator);

    delete_init_cap(sel4::init_thread::slot::ASID_CONTROL);
    delete_init_cap(sel4::init_thread::slot::IRQ_CONTROL);
    delete_init_cap(sel4::init_thread::slot::DOMAIN_SET);
    delete_init_cap(sel4::init_thread::slot::BOOT_INFO_FRAME);

    sel4::debug_println!(
        "ROOT_AUTHORITY_REDUCED|pool_slot={}|root_untyped_caps_remaining=0|service_untyped_caps=1|asid_control=deleted|asid_pool=retained_active_vspaces|irq_control=deleted|domain_set=deleted|bootinfo_frame=deleted|retained=root_CNode,root_VSpace,root_TCB,ASID_POOL,root_image_frames,root_ipc_buffer,mapped_child_frame_and_page_table_caps,task_TCB_admin,health_and_fault_endpoints",
        pool_slot
    );
    sel4::debug_println!(
        "POOL|limit_bytes={}|objects_allocated={}|accounted_object_bytes={}",
        POOL_BYTES,
        root_pool_objects,
        root_pool_bytes
    );
    sel4::debug_println!(
        "CAPINV|id=active-child-frame-mappings|type=FrameCaps|owner=bootstrap|recipient=bootstrap|object_count={}|rights=per-image-segment|purpose=retain active mapped frames so finalization does not unmap child VSpaces|state=retained_required",
        retained_frame_caps
    );
    sel4::debug_println!(
        "CAPINV|id=active-child-page-tables|type=PageTableCaps|owner=bootstrap|recipient=bootstrap|object_count={}|rights=full|purpose=retain mapped translation tables while child VSpaces are live|state=retained_required",
        retained_page_table_caps
    );
    sel4::debug_println!(
        "CAPINV|id=initial-asid-pool|type=ASIDPool|owner=kernel|recipient=bootstrap|root_cap_slot={}|rights=assign-existing-pool|purpose=ASID ownership for live child VSpaces|state=retained_required",
        sel4::init_thread::slot::ASID_POOL.index()
    );
    sel4::debug_println!(
        "CAPINV|id=bootstrap-image-frame-range|type=FrameRange|owner=kernel|recipient=bootstrap|root_slot_start={}|root_slot_end={}|rights=bootstrap-image-memory|purpose=keep running bootstrap image mapped|state=retained",
        image_frames_start,
        image_frames_end
    );
    sel4::debug_println!(
        "CAPINV|id=bootstrap-ipc-buffer|type=Frame|owner=kernel|recipient=bootstrap|root_cap_slot={}|rights=read_write|purpose=bootstrap system-call IPC buffer|state=retained",
        sel4::init_thread::slot::IPC_BUFFER.index()
    );
    sel4::debug_println!(
        "CAPINV|id=bootstrap-tcb|type=TCB|owner=kernel|recipient=bootstrap|root_cap_slot={}|rights=self-control|purpose=running bootstrap task|state=retained",
        sel4::init_thread::slot::TCB.index()
    );
    sel4::debug_println!(
        "CAPINV|id=request-endpoint-service-copy|type=Endpoint|source_cap_slot={}|owner=bootstrap|recipient=service|child_slot=1|rights=receive_only,no_grant|purpose=service receives permitted app requests and health messages|state=delegated",
        request_endpoint_source_slot
    );
    sel4::debug_println!(
        "CAPINV|id=request-endpoint-app-copy|type=Endpoint|source_cap_slot={}|owner=bootstrap|recipient=app-endpoint|child_slot=1|rights=send_only,no_grant,badge=513|purpose=single authorised request path|state=delegated",
        request_endpoint_source_slot
    );
    sel4::debug_println!(
        "CAPINV|id=bootstrap-health-send|type=Endpoint|owner=bootstrap|recipient=bootstrap|root_cap_slot={}|rights=send_only,badge=256|purpose=service heartbeat request|state=retained",
        root_health_send_slot
    );
    sel4::debug_println!(
        "CAPINV|id=bootstrap-notification-wait|type=Notification|owner=bootstrap|recipient=bootstrap|root_cap_slot={}|rights=wait_only|purpose=service completion acknowledgement|state=retained",
        root_notification_wait_slot
    );
    sel4::debug_println!(
        "CAPINV|id=bootstrap-fault-receive|type=Endpoint|owner=bootstrap|recipient=bootstrap|root_cap_slot={}|rights=receive_only|purpose=per-task kernel fault containment|state=retained",
        root_fault_receive_slot
    );
    sel4::debug_println!(
        "CAPINV|id=service-resource-pool|type=Untyped|owner=bootstrap|recipient=service|child_slot=5|size_bytes=65536|rights=retype|purpose=bounded service-owned object allocation|state=delegated_root_copy_deleted"
    );
    sel4::debug_println!(
        "DEVICE_ACCESS_MODEL|device_caps_delegated=0|device_mmio_mappings_in_apps=0|probe_paddr=0x09000000"
    );

    let root_health_send =
        sel4::init_thread::Slot::<sel4::cap_type::Endpoint>::from_index(root_health_send_slot)
            .cap();
    let root_notification_wait =
        sel4::init_thread::Slot::<sel4::cap_type::Notification>::from_index(
            root_notification_wait_slot,
        )
        .cap();
    let root_fault_receive =
        sel4::init_thread::Slot::<sel4::cap_type::Endpoint>::from_index(
            root_fault_receive_slot,
        )
        .cap();

    send_one(root_health_send, HEARTBEAT_LABEL, HEARTBEAT_VALUE);
    wait_notification(root_notification_wait);
    sel4::debug_println!("STEP4_SERVICE_BOOTSTRAP_HEARTBEAT_OK");

    app_endpoint
        .tcb
        .tcb_resume()
        .expect("failed to resume the authorised IPC probe");
    wait_notification(root_notification_wait);
    sel4::debug_println!("TEST_PASS|name=authorized_ipc");
    wait_fault(
        root_fault_receive,
        app_endpoint,
        CAP_FAULT_LABEL,
        "unassigned_endpoint",
    );
    sel4::debug_println!("TEST_PASS|name=unassigned_endpoint");

    app_memory_read
        .tcb
        .tcb_resume()
        .expect("failed to resume memory-read probe");
    wait_fault(
        root_fault_receive,
        app_memory_read,
        VM_FAULT_LABEL,
        "service_memory_read",
    );

    app_memory_write
        .tcb
        .tcb_resume()
        .expect("failed to resume memory-write probe");
    wait_fault(
        root_fault_receive,
        app_memory_write,
        VM_FAULT_LABEL,
        "service_memory_write",
    );
    sel4::debug_println!("TEST_PASS|name=memory_isolation");

    app_device
        .tcb
        .tcb_resume()
        .expect("failed to resume the device-address probe");
    wait_fault(
        root_fault_receive,
        app_device,
        VM_FAULT_LABEL,
        "device_address",
    );
    sel4::debug_println!("TEST_PASS|name=device_access");

    app_resource
        .tcb
        .tcb_resume()
        .expect("failed to resume the resource-allocation probe");
    wait_fault(
        root_fault_receive,
        app_resource,
        CAP_FAULT_LABEL,
        "service_resource_pool",
    );
    sel4::debug_println!("TEST_PASS|name=resource_allocation");

    send_one(root_health_send, HEARTBEAT_LABEL, HEARTBEAT_VALUE);
    wait_notification(root_notification_wait);
    sel4::debug_println!("TEST_PASS|name=fault_containment");

    sel4::debug_println!("LUNACORE_CAPABILITY_TESTS_PASSED");
    sel4::init_thread::suspend_self()
}

fn spawn_task<'a>(
    allocator: &mut ObjectAllocator,
    image: &'a impl Object<'a>,
    caller_vspace: sel4::cap::VSpace,
    asid_pool: sel4::cap::AsidPool,
    free_page_addr: usize,
    fault_endpoint_source: sel4::cap::Endpoint,
    badge: sel4::Word,
    endpoint: Option<(sel4::cap::Endpoint, sel4::CapRights, sel4::Word)>,
    notification: Option<sel4::cap::Notification>,
    resource_pool: Option<sel4::cap::Untyped>,
    service_canary: bool,
    self_cnode: bool,
    start_now: bool,
) -> TaskRecord {
    let role = match badge {
        0x501 => "service",
        0x502 => "app-endpoint",
        0x503 => "app-memory-read",
        0x506 => "app-memory-write",
        0x504 => "app-device",
        _ => "app-resource",
    };

    let child_space = create_child_vspace(
        allocator,
        image,
        caller_vspace,
        free_page_addr,
        asid_pool,
        role,
    );

    let child_cnode =
        allocator.allocate_variable_sized::<sel4::cap_type::CNode>(CSPACE_SIZE_BITS);

    if let Some((endpoint_source, rights, endpoint_badge)) = endpoint {
        mint_into_child(child_cnode, 1, endpoint_source, rights, endpoint_badge);
    }

    if let Some(notification_source) = notification {
        mint_into_child(
            child_cnode,
            2,
            notification_source,
            sel4::CapRights::write_only(),
            0,
        );
        sel4::debug_println!(
            "CAPINV|id=service-notification-signal|type=Notification|source_cap_slot={}|owner=bootstrap|recipient={}|child_slot=2|rights=signal_only|purpose=acknowledge accepted request or health message|state=delegated",
            notification_source.bits(),
            role
        );
    }

    if service_canary {
        let _canary_frame = map_service_canary(
            allocator,
            child_space.vspace,
            child_space.image_base,
        );
    }

    if self_cnode {
        let guard = sel4::CNodeCapData::skip_high_bits(CSPACE_SIZE_BITS).into_word();
        child_cnode
            .absolute_cptr_from_bits_with_depth(4, CSPACE_SIZE_BITS)
            .mint(
                &sel4::init_thread::slot::CNODE.cap().absolute_cptr(child_cnode),
                sel4::CapRights::all(),
                guard,
            )
            .expect("failed to delegate the task's own bounded CNode");

        sel4::debug_println!(
            "CAPINV|id={}-self-cspace|type=CNode|owner=bootstrap|recipient={}|child_slot=4|rights=self-Cspace-only|purpose=allocate only into the task's own CSpace|state=delegated",
            role,
            role
        );
    }

    if let Some(pool) = resource_pool {
        mint_into_child(child_cnode, 5, pool, sel4::CapRights::all(), 0);
        allocator.delete_cap(pool);
    }

    let tcb = allocator.allocate_fixed_sized::<sel4::cap_type::Tcb>();
    let fault_slot = allocator.next_root_fault_cap(fault_endpoint_source, badge);

    tcb.tcb_configure(
        sel4::init_thread::Slot::<sel4::cap_type::Endpoint>::from_index(fault_slot).cptr(),
        child_cnode,
        sel4::CNodeCapData::skip_high_bits(CSPACE_SIZE_BITS),
        child_space.vspace,
        child_space.ipc_buffer_addr as sel4::Word,
        child_space.ipc_buffer_cap,
    )
    .expect("failed to configure child TCB");

    // TCB_Configure derives the kernel fault endpoint into the TCB's internal
    // fault-handler slot. Remove the temporary root-side sender cap immediately.
    allocator.delete_slot::<sel4::cap_type::Endpoint>(fault_slot);

    let cnode_source_slot = child_cnode.bits() as usize;
    let vspace_source_slot = child_space.vspace.bits() as usize;
    let ipc_buffer_slot = child_space.ipc_buffer_cap.bits() as usize;
    let tcb_slot = tcb.bits() as usize;

    // TCB_Configure installed the CSpace and VSpace roots in the TCB. Delete
    // the bootstrap's redundant source copies; retain the mapped frame and
    // page-table capabilities because finalizing them would unmap live memory.
    allocator.delete_cap(child_space.vspace);
    allocator.delete_cap(child_cnode);
    let mut context = sel4::UserContext::default();
    *context.pc_mut() = image.entry().try_into().unwrap();
    tcb.tcb_write_all_registers(start_now, &mut context)
        .expect("failed to install child entry context");

    sel4::debug_println!(
        "TASK_CREATED|role={}|badge={}|tcb_slot={}|cnode_source_slot={}|vspace_source_slot={}|started={}",
        role,
        badge,
        tcb_slot,
        cnode_source_slot,
        vspace_source_slot,
        if start_now { 1 } else { 0 }
    );
    sel4::debug_println!(
        "CAPINV|id={}-cspace|type=CNode|owner=bootstrap|recipient={}|root_source_slot={}|rights=TCB-configured-root|purpose=independent child CSpace|state=installed_in_TCB_root_copy_deleted",
        role,
        role,
        cnode_source_slot
    );
    sel4::debug_println!(
        "CAPINV|id={}-vspace|type=VSpace|owner=bootstrap|recipient={}|root_source_slot={}|rights=TCB-configured-root|purpose=independent ASID-assigned address space|state=installed_in_TCB_root_copy_deleted",
        role,
        role,
        vspace_source_slot
    );
    sel4::debug_println!(
        "CAPINV|id={}-tcb|type=TCB|owner=bootstrap|recipient=bootstrap|task={}|root_cap_slot={}|rights=administer-task|purpose=task lifecycle and fault containment|state=retained_root",
        role,
        role,
        role,
        tcb_slot
    );
    sel4::debug_println!(
        "CAPINV|id={}-ipc-buffer|type=Frame|root_cap_slot={}|owner=bootstrap|recipient=bootstrap|rights=read_write,no_grant|purpose=keep the configured IPC buffer mapped|state=retained_required",
        role,
        ipc_buffer_slot
    );
    sel4::debug_println!(
        "CAPINV|id={}-fault-handler|type=Endpoint|object_slot={}|owner=bootstrap|recipient=kernel-TCB-{}|rights=send_only,badge={}|purpose=kernel-delivered task fault|state=retained_by_TCB",
        role,
        fault_endpoint_source.bits(),
        role,
        badge
    );

    TaskRecord {
        role,
        badge,
        tcb,
        tcb_slot,
    }
}

fn mint_root<T: sel4::CapType>(
    allocator: &mut ObjectAllocator,
    source: sel4::Cap<T>,
    rights: sel4::CapRights,
    badge: sel4::Word,
) -> usize {
    let slot_index = allocator.allocate_slot_index();
    sel4::init_thread::slot::CNODE
        .cap()
        .absolute_cptr(sel4::init_thread::Slot::<T>::from_index(slot_index).cptr())
        .mint(
            &sel4::init_thread::slot::CNODE.cap().absolute_cptr(source),
            rights,
            badge,
        )
        .expect("failed to mint a restricted bootstrap capability");
    slot_index
}

fn mint_into_child<T: sel4::CapType>(
    child_cnode: sel4::cap::CNode,
    child_slot: usize,
    source: sel4::Cap<T>,
    rights: sel4::CapRights,
    badge: sel4::Word,
) {
    child_cnode
        .absolute_cptr_from_bits_with_depth(child_slot as sel4::Word, CSPACE_SIZE_BITS)
        .mint(
            &sel4::init_thread::slot::CNODE.cap().absolute_cptr(source),
            rights,
            badge,
        )
        .expect("failed to mint a role-specific child capability");
}

fn wait_fault(
    fault_receiver: sel4::cap::Endpoint,
    task: TaskRecord,
    expected_label: sel4::Word,
    name: &str,
) {
    let (info, badge) = fault_receiver.recv(());
    assert_eq!(badge, task.badge, "fault badge did not identify expected task");
    assert_eq!(
        info.label(),
        expected_label,
        "unexpected kernel fault type for adversarial probe"
    );

    task.tcb
        .tcb_suspend()
        .expect("failed to suspend a faulted application TCB");

    sel4::debug_println!(
        "FAULT_CONTAINED|name={}|role={}|badge={}|label={}|tcb_slot={}|suspended=1",
        name,
        task.role,
        badge,
        info.label(),
        task.tcb_slot
    );
}

fn send_one(endpoint: sel4::cap::Endpoint, label: sel4::Word, value: sel4::Word) {
    sel4::with_ipc_buffer_mut(|buffer| {
        buffer.msg_regs_mut()[0] = value;
    });
    endpoint.send(sel4::MessageInfo::new(label, 0, 0, 1));
}

fn wait_notification(notification: sel4::cap::Notification) {
    let _ = notification.wait();
}

fn delete_init_cap<T: sel4::CapType>(slot: sel4::init_thread::Slot<T>) {
    sel4::init_thread::slot::CNODE
        .cap()
        .absolute_cptr(slot.cptr())
        .delete()
        .expect("failed to delete an unused initial capability");
}

#[repr(C, align(4096))]
struct FreePagePlaceholder(#[allow(dead_code)] [u8; GRANULE_SIZE]);

static mut FREE_PAGE_PLACEHOLDER: FreePagePlaceholder =
    FreePagePlaceholder([0; GRANULE_SIZE]);

const GRANULE_SIZE: usize = sel4::FrameObjectType::GRANULE.bytes();

fn init_free_page_addr(bootinfo: &sel4::BootInfo) -> usize {
    let address = ptr::addr_of!(FREE_PAGE_PLACEHOLDER) as usize;
    get_user_image_frame_slot(bootinfo, address)
        .cap()
        .frame_unmap()
        .expect("failed to unmap the root free-page placeholder");
    address
}

fn get_user_image_frame_slot(
    bootinfo: &sel4::BootInfo,
    address: usize,
) -> sel4::init_thread::Slot<sel4::cap_type::Granule> {
    unsafe extern "C" {
        static __executable_start: usize;
    }
    let image_base = ptr::addr_of!(__executable_start) as usize;
    bootinfo
        .user_image_frames()
        .index(address / GRANULE_SIZE - image_base / GRANULE_SIZE)
}
