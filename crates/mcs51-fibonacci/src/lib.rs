//! `#[no_std]` Fibonacci demonstration crate for the MCS51 LLVM backend.
//!
//! Computes Fibonacci numbers using only `u8` addition (no multiply).  Used
//! as an end-to-end integration test: `fib(9) = 34` is verified inside the
//! `s51` (uCSim) 8051 simulator via `tests/e2e/run_fibonacci_test.sh`.
//!
//! Build with:
//! ```text
//! cargo +nightly build -Z build-std=core -p mcs51-fibonacci \
//!     --target targets/mcs51-unknown-none-elf.json
//! ```

#![no_std]

/// Compute the nth Fibonacci number (0-indexed, iterative, wrapping `u8`).
///
/// - `fib(0)` = 0
/// - `fib(1)` = 1
/// - `fib(9)` = 34
///
/// # Overflow
/// The return type is `u8`, which wraps silently for `n ≥ 14`
/// (fib(14) = 377 overflows to 121).  The function is exported as a `#[no_std]`
/// e2e smoke test for `n = 9` only; callers requiring larger values must use
/// a wider type.
#[no_mangle]
pub extern "C" fn fib(n: u8) -> u8 {
    if n < 2 {
        return n;
    }
    let mut a: u8 = 0;
    let mut b: u8 = 1;
    let mut i: u8 = 2;
    while i <= n {
        let c = a.wrapping_add(b);
        a = b;
        b = c;
        i = i.wrapping_add(1);
    }
    b
}
