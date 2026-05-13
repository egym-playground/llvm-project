#![no_std]

/// Add two bytes together (wrapping).
///
/// This is the Rust integration PoC — compiled via rustc → llc (MCS51) → sdas8051 → ucsim.
#[no_mangle]
pub extern "C" fn rust_add(a: u8, b: u8) -> u8 {
    a.wrapping_add(b)
}

/// Panic handler (required by #[no_std])
#[cfg(not(test))]
#[panic_handler]
fn panic(_info: &core::panic::PanicInfo) -> ! {
    loop {}
}
