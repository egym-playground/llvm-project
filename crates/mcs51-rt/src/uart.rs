//! UART output for MCS51 (8051) — polling, no interrupts.
//!
//! SBUF is at SFR address `0x99`. TI (transmit interrupt) is bit 1 of SCON at
//! `0x98`.
//!
//! Rust does not yet have a validated inline-assembly path for this experimental
//! `mcs51` target, so these helpers use volatile byte access to the direct SFR
//! addresses as a parser-safe placeholder until target-specific asm is ready.

use core::ptr::{read_volatile, write_volatile};

const SCON_ADDR: *mut u8 = 0x98 as *mut u8;
const SBUF_ADDR: *mut u8 = 0x99 as *mut u8;
const TI_MASK: u8 = 1 << 1;

/// Write one byte to UART.
///
/// # Safety
/// Must be called only after UART is initialized (SCON, TMOD, TH1 configured).
#[inline]
pub unsafe fn write_byte(byte: u8) {
    write_volatile(SBUF_ADDR, byte);

    while read_volatile(SCON_ADDR) & TI_MASK == 0 {}

    let scon = read_volatile(SCON_ADDR);
    write_volatile(SCON_ADDR, scon & !TI_MASK);
}

/// Write a byte slice to UART.
///
/// # Safety
/// Same as [`write_byte`].
#[inline]
pub unsafe fn write_bytes(buf: &[u8]) {
    for &byte in buf {
        write_byte(byte);
    }
}

/// Write a `u16` as decimal ASCII digits to UART.
///
/// # Safety
/// Same as [`write_byte`].
#[inline]
pub unsafe fn print_u16(mut n: u16) {
    if n == 0 {
        write_byte(b'0');
        return;
    }

    let mut buf = [0u8; 5];
    let mut i = buf.len();
    while n > 0 {
        i -= 1;
        buf[i] = b'0' + (n % 10) as u8;
        n /= 10;
    }

    write_bytes(&buf[i..]);
}
