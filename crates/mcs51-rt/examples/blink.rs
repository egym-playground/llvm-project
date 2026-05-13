#![no_std]
#![no_main]

use mcs51_rt::entry;

// C8051F410 P0 port register (SFR at 0x80)
const P0: *mut u8 = 0x80 as *mut u8;

entry!(main);

fn main() -> ! {
    loop {
        unsafe {
            let val = P0.read_volatile();
            P0.write_volatile(val ^ 1);
        }

        for _ in 0..1000u16 {
            core::hint::black_box(());
        }
    }
}
