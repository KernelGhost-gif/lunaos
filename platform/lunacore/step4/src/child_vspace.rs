// Based on seL4/rust-sel4@f631577eb7def6fe6fb57fcaf7b8fd61bf144fcc.
// SPDX-License-Identifier: BSD-2-Clause
use alloc::vec::Vec;
use core::ops::Range;

use object::{
    Object, ObjectSegment, SegmentFlags,
    elf::{PF_R, PF_W, PF_X},
};

use crate::object_allocator::ObjectAllocator;

const GRANULE_SIZE: usize = sel4::FrameObjectType::GRANULE.bytes();
const CANARY_VADDR: usize = 0x7000_0000;

pub(crate) struct ChildVSpace {
    pub(crate) vspace: sel4::cap::VSpace,
    pub(crate) ipc_buffer_addr: usize,
    pub(crate) ipc_buffer_cap: sel4::cap::Granule,
    pub(crate) mapped_footprint: Range<usize>,
}

pub(crate) fn create_child_vspace<'a>(
    allocator: &mut ObjectAllocator,
    image: &'a impl Object<'a>,
    caller_vspace: sel4::cap::VSpace,
    free_page_addr: usize,
    asid_pool: sel4::cap::AsidPool,
    role: &str,
) -> ChildVSpace {
    let child_vspace = allocator.allocate_fixed_sized::<sel4::cap_type::VSpace>();
    asid_pool
        .asid_pool_assign(child_vspace)
        .expect("failed to assign an ASID to child VSpace");

    let image_footprint = footprint(image);
    map_intermediate_translation_tables(
        allocator,
        child_vspace,
        image_footprint.start..(image_footprint.end + GRANULE_SIZE),
        1,
        role,
    );
    map_image(
        allocator,
        child_vspace,
        image_footprint.clone(),
        image,
        caller_vspace,
        free_page_addr,
        role,
    );

    let ipc_buffer_addr = image_footprint.end;
    let ipc_buffer_cap = allocator.allocate_fixed_sized::<sel4::cap_type::Granule>();
    ipc_buffer_cap
        .frame_map(
            child_vspace,
            ipc_buffer_addr,
            sel4::CapRights::read_write(),
            sel4::VmAttributes::DEFAULT | sel4::VmAttributes::EXECUTE_NEVER,
        )
        .expect("failed to map child IPC buffer");
    allocator.note_retained_frame();

    ChildVSpace {
        vspace: child_vspace,
        ipc_buffer_addr,
        ipc_buffer_cap,
        mapped_footprint: image_footprint.start..(image_footprint.end + GRANULE_SIZE),
    }
}

pub(crate) fn map_service_canary(
    allocator: &mut ObjectAllocator,
    vspace: sel4::cap::VSpace,
    mapped_footprint: Range<usize>,
) -> sel4::cap::Granule {
    // Reuse every translation-table object whose span already intersects the
    // ELF + IPC-buffer mapping. Allocate only from the first level whose table
    // region is not covered; remapping an existing table slot would fail.
    let first_unmapped_level =
        (1..sel4::vspace_levels::NUM_LEVELS).find(|level| {
            let span_bytes = 1usize << sel4::vspace_levels::span_bits(*level);
            let table_start = round_down(CANARY_VADDR, span_bytes);
            let table_end = table_start + span_bytes;
            table_end <= mapped_footprint.start || table_start >= mapped_footprint.end
        });
    if let Some(first_level) = first_unmapped_level {
        map_intermediate_translation_tables(
            allocator,
            vspace,
            CANARY_VADDR..(CANARY_VADDR + GRANULE_SIZE),
            first_level,
            "service-canary",
        );
    }

    let frame = allocator.allocate_fixed_sized::<sel4::cap_type::Granule>();
    frame
        .frame_map(
            vspace,
            CANARY_VADDR,
            sel4::CapRights::read_write(),
            sel4::VmAttributes::DEFAULT | sel4::VmAttributes::EXECUTE_NEVER,
        )
        .expect("failed to map service-private canary");
    allocator.note_retained_frame();

    sel4::debug_println!(
        "CAPINV|id=service-canary-root-map-cap|type=Frame|root_cap_slot={}|owner=bootstrap|recipient=bootstrap|rights=read_write|purpose=retain service-private mapping at {:#x}|state=retained_required",
        frame.bits(),
        CANARY_VADDR
    );
    frame
}

fn footprint<'a>(image: &'a impl Object<'a>) -> Range<usize> {
    let min: usize = image
        .segments()
        .map(|segment| segment.address())
        .min()
        .expect("child ELF contains no loadable segments")
        .try_into()
        .unwrap();
    let max: usize = image
        .segments()
        .map(|segment| segment.address() + segment.size())
        .max()
        .unwrap()
        .try_into()
        .unwrap();
    coarsen_footprint(&(min..max), GRANULE_SIZE)
}

fn map_intermediate_translation_tables(
    allocator: &mut ObjectAllocator,
    vspace: sel4::cap::VSpace,
    footprint: Range<usize>,
    first_level: usize,
    role: &str,
) {
    for level in first_level..sel4::vspace_levels::NUM_LEVELS {
        let span_bytes = 1usize << sel4::vspace_levels::span_bits(level);
        let footprint_at_level = coarsen_footprint(&footprint, span_bytes);
        for index in 0..(footprint_at_level.len() / span_bytes) {
            let object_type = sel4::TranslationTableObjectType::from_level(level)
                .expect("unsupported AArch64 translation-table level");
            let address = footprint_at_level.start + index * span_bytes;
            let table = allocator
                .allocate(object_type.blueprint())
                .cast::<sel4::cap_type::UnspecifiedIntermediateTranslationTable>();
            table
                .generic_intermediate_translation_table_map(
                    object_type,
                    vspace,
                    address,
                    sel4::VmAttributes::DEFAULT,
                )
                .expect("failed to map an intermediate translation table");
            allocator.note_retained_page_table();

            sel4::debug_println!(
                "CAPINV|id={}-page-table-l{}-{}|type=PageTable|root_cap_slot={}|owner=bootstrap|recipient=bootstrap|rights=full|purpose=active VSpace translation table|state=retained_required",
                role,
                level,
                index,
                table.bits()
            );
        }
    }
}

fn map_image<'a>(
    allocator: &mut ObjectAllocator,
    vspace: sel4::cap::VSpace,
    footprint: Range<usize>,
    image: &'a impl Object<'a>,
    caller_vspace: sel4::cap::VSpace,
    free_page_addr: usize,
    role: &str,
) {
    let page_count = footprint.len() / GRANULE_SIZE;
    let mut pages = (0..page_count)
        .map(|_| {
            (
                allocator.allocate_fixed_sized::<sel4::cap_type::Granule>(),
                sel4::CapRightsBuilder::none(),
                false,
                false,
            )
        })
        .collect::<Vec<(sel4::cap::Granule, sel4::CapRightsBuilder, bool, bool)>>();

    // Zero all newly allocated pages before loading any ELF file bytes. This
    // initializes BSS and padding and prevents stale physical contents leaking.
    for (page_cap, _, _, _) in &pages {
        page_cap
            .frame_map(
                caller_vspace,
                free_page_addr,
                sel4::CapRights::read_write(),
                sel4::VmAttributes::DEFAULT | sel4::VmAttributes::EXECUTE_NEVER,
            )
            .expect("failed to map a frame for zero initialization");
        unsafe {
            core::ptr::write_bytes(free_page_addr as *mut u8, 0, GRANULE_SIZE);
        }
        page_cap
            .frame_unmap()
            .expect("failed to unmap a zero-initialized frame");
    }

    for segment in image.segments() {
        let segment_addr: usize = segment.address().try_into().unwrap();
        let segment_size: usize = segment.size().try_into().unwrap();
        let segment_footprint =
            coarsen_footprint(&(segment_addr..(segment_addr + segment_size)), GRANULE_SIZE);
        let segment_page_count = segment_footprint.len() / GRANULE_SIZE;

        let segment_data = segment.data().expect("ELF segment has no data slice");
        let data_footprint = coarsen_footprint(
            &(segment_addr..(segment_addr + segment_data.len())),
            GRANULE_SIZE,
        );
        let data_page_count = data_footprint.len() / GRANULE_SIZE;
        let page_offset = (segment_footprint.start - footprint.start) / GRANULE_SIZE;

        for (_, rights, executable, writable) in
            &mut pages[page_offset..][..segment_page_count]
        {
            match segment.flags() {
                SegmentFlags::Elf { p_flags, .. } => {
                    if p_flags.contains(PF_R) {
                        *rights = rights.read(true);
                    }
                    if p_flags.contains(PF_W) {
                        *rights = rights.write(true);
                        *writable = true;
                    }
                    if p_flags.contains(PF_X) {
                        *rights = rights.grant(true);
                        *executable = true;
                    }
                }
                _ => panic!("non-ELF segment in child image"),
            }
        }

        let mut data = segment_data;
        let mut offset_into_page = segment_addr % GRANULE_SIZE;
        for (page_cap, _, _, _) in &pages[page_offset..][..data_page_count] {
            let data_len = (GRANULE_SIZE - offset_into_page).min(data.len());
            if data_len != 0 {
                page_cap
                    .frame_map(
                        caller_vspace,
                        free_page_addr,
                        sel4::CapRights::read_write(),
                        sel4::VmAttributes::DEFAULT | sel4::VmAttributes::EXECUTE_NEVER,
                    )
                    .expect("failed to map a frame for ELF copying");
                unsafe {
                    ((free_page_addr + offset_into_page) as *mut u8)
                        .copy_from(data.as_ptr(), data_len);
                }
                page_cap
                    .frame_unmap()
                    .expect("failed to unmap an ELF copy frame");
                data = &data[data_len..];
            }
            offset_into_page = 0;
        }
    }

    for (index, (page_cap, rights, executable, writable)) in
        pages.into_iter().enumerate()
    {
        assert!(
            !(executable && writable),
            "W^X violation in child ELF mapping at page {}",
            index
        );
        let address = footprint.start + index * GRANULE_SIZE;
        let attributes = if executable {
            sel4::VmAttributes::DEFAULT
        } else {
            sel4::VmAttributes::DEFAULT | sel4::VmAttributes::EXECUTE_NEVER
        };
        page_cap
            .frame_map(vspace, address, rights.build(), attributes)
            .expect("failed to map a child ELF page");
        allocator.note_retained_frame();

        sel4::debug_println!(
            "CAPINV|id={}-image-frame-{}|type=Frame|root_cap_slot={}|owner=bootstrap|recipient=bootstrap|rights={}|purpose=retain task image mapping at {:#x}|state=retained_required",
            role,
            index,
            page_cap.bits(),
            if executable { "read_only_executable" } else { "segment_rights_non_executable" },
            address
        );
    }
}

fn coarsen_footprint(footprint: &Range<usize>, granularity: usize) -> Range<usize> {
    round_down(footprint.start, granularity)..footprint.end.next_multiple_of(granularity)
}

const fn round_down(value: usize, base: usize) -> usize {
    value - value % base
}
