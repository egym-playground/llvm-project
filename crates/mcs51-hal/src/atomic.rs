//! Critical section implementation using the EA (global interrupt enable) bit.
//!
//! EA is bit 7 of IE (Interrupt Enable register, SFR 0xA8).
//! Disabling EA prevents all interrupts, making the section atomic.
//! This crate uses volatile SFR access instead of inline asm because the
//! experimental Rust `mcs51` target does not yet have a validated inline-asm path.

use core::ptr::{read_volatile, write_volatile};

const IE_ADDR: *mut u8 = 0xA8 as *mut u8;
const EA_MASK: u8 = 1 << 7;

/// RAII guard that restores the IE register on drop.
struct CriticalSection {
    ie_addr: *mut u8,
    ie_save: u8,
}

impl Drop for CriticalSection {
    fn drop(&mut self) {
        unsafe { exit_critical_at(self.ie_addr, self.ie_save) };
    }
}

#[inline]
unsafe fn enter_critical_at(ie_addr: *mut u8) -> u8 {
    let ie_val = read_volatile(ie_addr);
    write_volatile(ie_addr, ie_val & !EA_MASK);
    ie_val
}

#[inline]
unsafe fn exit_critical_at(ie_addr: *mut u8, ie_save: u8) {
    write_volatile(ie_addr, ie_save);
}

/// Enter a critical section by disabling all interrupts (clear EA).
///
/// Returns the previous IE register value for restoration.
///
/// # Safety
/// Must be paired with [`exit_critical`]. Do not call recursively.
#[inline]
pub unsafe fn enter_critical() -> u8 {
    enter_critical_at(IE_ADDR)
}

/// Exit a critical section by restoring the previous IE register value.
///
/// # Safety
/// Must be called with the token returned by [`enter_critical`].
#[inline]
pub unsafe fn exit_critical(ie_save: u8) {
    exit_critical_at(IE_ADDR, ie_save)
}

#[inline]
unsafe fn with_critical_on<F, R>(ie_addr: *mut u8, f: F) -> R
where
    F: FnOnce() -> R,
{
    let guard = CriticalSection {
        ie_addr,
        ie_save: enter_critical_at(ie_addr),
    };
    let result = f();
    drop(guard);
    result
}

/// Execute a closure inside a critical section.
///
/// # Safety
/// - Must not be called recursively (EA save/restore is not stacked).
/// - The closure must not call [`enter_critical`] again.
/// - On `no_std` targets without unwinding, a panic in `f` transfers control
///   directly to the panic handler; the guard cannot run and interrupts remain
///   disabled until the handler resets or halts the system.
#[inline]
pub unsafe fn with_critical<F, R>(f: F) -> R
where
    F: FnOnce() -> R,
{
    with_critical_on(IE_ADDR, f)
}

#[cfg(test)]
mod tests {
    use super::with_critical_on;
    use core::ptr::read_volatile;
    use std::panic::{catch_unwind, AssertUnwindSafe};

    #[test]
    fn with_critical_restores_ie_after_success() {
        let mut ie = 0x80u8;
        let ie_ptr = &mut ie as *mut u8;
        let result = unsafe { with_critical_on(ie_ptr, || read_volatile(ie_ptr)) };
        assert_eq!(result, 0);
        assert_eq!(ie, 0x80);
    }

    #[test]
    fn with_critical_restores_ie_after_panic() {
        let mut ie = 0x80u8;
        let ie_ptr = &mut ie as *mut u8;
        let result = catch_unwind(AssertUnwindSafe(|| unsafe {
            with_critical_on(ie_ptr, || panic!("boom"))
        }));
        assert!(result.is_err());
        assert_eq!(ie, 0x80);
    }
}
