#![no_std]
#![no_main]
#[path = "../runtime.rs"]
mod runtime;
#[path = "../app_common.rs"]
mod app_common;
fn main() -> ! {
    app_common::read_unmapped_device_address()
}
