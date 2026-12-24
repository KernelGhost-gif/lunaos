#![no_std]
#![no_main]
#[path = "../runtime.rs"]
mod runtime;
#[path = "../app_common.rs"]
mod app_common;
fn main() -> ! {
    app_common::send_authorized_request_then_fault()
}
