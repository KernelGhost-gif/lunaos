// Based on seL4/rust-sel4@f631577eb7def6fe6fb57fcaf7b8fd61bf144fcc.
// SPDX-License-Identifier: BSD-2-Clause
use core::ptr;

use one_shot_mutex::sync::RawOneShotMutex;
use sel4_dlmalloc::{StaticDlmalloc, StaticHeap};
use sel4_panicking::catch_unwind;
use sel4_panicking_env::abort;

use crate::main;

const STACK_SIZE: usize = 64 * 1024;
sel4_runtime_common::declare_stack!(STACK_SIZE);

const HEAP_SIZE: usize = 64 * 1024;
static STATIC_HEAP: StaticHeap<HEAP_SIZE> = StaticHeap::new();

#[global_allocator]
static GLOBAL_ALLOCATOR: StaticDlmalloc<RawOneShotMutex> =
    StaticDlmalloc::new(STATIC_HEAP.bounds());

sel4_panicking_env::register_debug_put_char!(sel4::debug_put_char);
sel4_runtime_common::declare_entrypoint_with_stack_init!();
sel4_runtime_common::declare_rust_entrypoint! { entrypoint() }

fn entrypoint() -> ! {
    unsafe {
        sel4::set_ipc_buffer(get_ipc_buffer().as_mut().unwrap());
    }
    match catch_unwind(main) {
        Ok(never) => never,
        Err(_) => abort!("child task panicked"),
    }
}

fn get_ipc_buffer() -> *mut sel4::IpcBuffer {
    unsafe extern "C" {
        static _end: usize;
    }
    let address = (ptr::addr_of!(_end) as usize).next_multiple_of(4096);
    address as *mut sel4::IpcBuffer
}
