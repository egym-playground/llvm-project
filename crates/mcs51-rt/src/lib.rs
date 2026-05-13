#![no_std]
#![no_main]

//! `mcs51-rt` — minimal runtime for MCS-51 bare-metal Rust programs.
//!
//! # Usage
//!
//! ```ignore
//! #![no_std]
//! #![no_main]
//!
//! use mcs51_rt::entry;
//!
//! entry!(main);
//!
//! fn main() -> ! {
//!     loop {}
//! }
//! ```
//!
//! # Reset vector
//!
//! The 8051 begins execution at address `0x0000` on reset.
//! `mcs51-rt` emits a 3-byte `LJMP` reset trampoline there and places `_start`
//! at `0x0033`, immediately after the fixed interrupt-vector window.
//!
//! # Current limitations
//!
//! This crate is intentionally a structural PoC. `_start` does not yet set the
//! stack pointer, zero `.bss`, or copy `.data` from flash into IDATA. The
//! interrupt stubs also spin forever instead of returning with `RETI`. Those
//! gaps are documented so the crate is not mistaken for a production runtime.

mod vector_table;
pub mod uart;

use core::panic::PanicInfo;

const RESET_OPCODE_LJMP: u8 = 0x02;
const START_ADDR_HI: u8 = 0x00;
const START_ADDR_LO: u8 = 0x33;

#[used]
#[link_section = ".reset"]
static RESET_VECTOR: [u8; 3] = [RESET_OPCODE_LJMP, START_ADDR_HI, START_ADDR_LO];

/// Default panic handler: spin forever.
#[panic_handler]
fn panic(_info: &PanicInfo) -> ! {
    loop {}
}

/// Runtime entry point reached from the reset-vector trampoline.
///
/// This skeleton intentionally performs no C runtime init yet: no stack-pointer
/// fixup, no `.data` copy, and no `.bss` zeroing.
#[no_mangle]
#[link_section = ".text.start"]
pub unsafe extern "C" fn _start() -> ! {
    extern "C" {
        fn main() -> !;
    }

    main()
}

/// Macro to mark the user entry point.
///
/// Apply to a `fn main() -> !` function. The linker script places the reset
/// trampoline at `0x0000`, `_start` at `0x0033`, and the runtime then calls the
/// exported `main` symbol.
///
/// ```ignore
/// use mcs51_rt::entry;
///
/// entry!(main);
///
/// fn main() -> ! {
///     loop {}
/// }
/// ```
#[macro_export]
macro_rules! entry {
    ($path:path) => {
        #[export_name = "main"]
        pub unsafe extern "C" fn __mcs51_rt_main() -> ! {
            let f: fn() -> ! = $path;
            f()
        }
    };
}
