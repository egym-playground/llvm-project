//! Blink LED on P0.0 at ~1 Hz using busy-wait delay.
//!
//! Assumes C8051F410 running at 25 MHz internal oscillator.
//! P0.0 is configured as push-pull output via XBR/P0MDOUT (not done here).
#![no_std]
#![no_main]

use mcs51_hal::gpio::{toggle_pin, Port};
use mcs51_rt::entry;

/// Busy-wait delay of approximately N milliseconds at 25 MHz.
/// Each iteration ≈ 25 cycles; 1 ms ≈ 1000 iterations.
fn delay_ms(ms: u16) {
    let mut i: u16 = 0;
    while i < ms.wrapping_mul(1000) {
        core::hint::black_box(());
        i = i.wrapping_add(1);
    }
}

entry!(main);

fn main() -> ! {
    loop {
        unsafe { toggle_pin(Port::P0, 0) };
        delay_ms(500);
    }
}
