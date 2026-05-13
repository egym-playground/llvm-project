//! GPIO port abstraction for MCS51 (C8051F410).
//!
//! Ports P0–P3 are memory-mapped at SFR addresses 0x80, 0x90, 0xA0, 0xB0.
//! Reading returns pin input values; writing sets output latch.

/// Port number (P0–P3).
///
/// Discriminant is the SFR base address of the port latch.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Port {
    /// Port 0 — SFR address `0x80`.
    P0 = 0x80,
    /// Port 1 — SFR address `0x90`.
    P1 = 0x90,
    /// Port 2 — SFR address `0xA0`.
    P2 = 0xA0,
    /// Port 3 — SFR address `0xB0`.
    P3 = 0xB0,
}

#[inline]
fn pin_mask(pin: u8) -> u8 {
    assert!(pin < 8, "pin index out of range: {}", pin);
    1u8 << pin
}

/// GPIO output — write a byte to a port.
///
/// # Safety
/// Writes directly to SFR memory. Must be called after port is configured as output.
#[inline]
pub unsafe fn write_port(port: Port, value: u8) {
    let addr = port as u16 as *mut u8;
    addr.write_volatile(value);
}

/// GPIO input — read a byte from a port.
///
/// # Safety
/// Reads directly from SFR memory.
#[inline]
pub unsafe fn read_port(port: Port) -> u8 {
    let addr = port as u16 as *const u8;
    addr.read_volatile()
}

/// Set a single pin on a port (1 = high).
///
/// # Safety
/// `pin` must be in the range `0..=7` and the call performs a non-atomic
/// read-modify-write on the port register.
#[inline]
pub unsafe fn set_pin(port: Port, pin: u8) {
    debug_assert!(pin < 8);
    let val = read_port(port);
    write_port(port, val | pin_mask(pin));
}

/// Clear a single pin on a port (0 = low).
///
/// # Safety
/// `pin` must be in the range `0..=7` and the call performs a non-atomic
/// read-modify-write on the port register.
#[inline]
pub unsafe fn clear_pin(port: Port, pin: u8) {
    debug_assert!(pin < 8);
    let val = read_port(port);
    write_port(port, val & !pin_mask(pin));
}

/// Toggle a single pin on a port.
///
/// # Safety
/// `pin` must be in the range `0..=7` and the call performs a non-atomic
/// read-modify-write on the port register.
#[inline]
pub unsafe fn toggle_pin(port: Port, pin: u8) {
    debug_assert!(pin < 8);
    let val = read_port(port);
    write_port(port, val ^ pin_mask(pin));
}

#[cfg(test)]
mod tests {
    use super::pin_mask;
    use std::panic::{catch_unwind, AssertUnwindSafe};

    #[test]
    fn pin_mask_maps_valid_pins() {
        assert_eq!(pin_mask(0), 0x01);
        assert_eq!(pin_mask(7), 0x80);
    }

    #[test]
    fn pin_mask_rejects_out_of_range_pins() {
        let result = catch_unwind(AssertUnwindSafe(|| pin_mask(8)));
        assert!(result.is_err());
    }
}

