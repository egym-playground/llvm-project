//! Software arithmetic builtins for the MCS-51 LLVM backend.
//!
//! The MCS51 LLVM backend custom-lowers `i16` arithmetic operations
//! (`ISD::MUL`, `ISD::UDIV`, `ISD::SHL`, `ISD::SRL`, `ISD::SRA`) into
//! GCC-compatible libcall symbols. This crate supplies those symbols so that
//! both C (via SDCC) and `#[no_std]` Rust programs link successfully.
//!
//! All exported functions are `#[no_mangle] unsafe extern "C"` so they are
//! ABI-transparent to the C runtime.  The multiplications use native `i8 *`
//! which the backend lowers to the hardware `MUL AB` instruction (opcode
//! `0xA4`).
//!
//! # Symbols provided
//!
//! | Symbol | Operation |
//! |---|---|
//! | [`__mulhi3`] | signed `i16 × i16 → i16` (wrapping) |
//! | [`__umulhi3`] | unsigned `u16 × u16 → u16` (truncated) |
//! | [`__divhi3`] | signed `i16 ÷ i16` |
//! | [`__udivhi3`] | unsigned `u16 ÷ u16` |
//! | [`__modhi3`] | signed `i16 % i16` |
//! | [`__umodhi3`] | unsigned `u16 % u16` |
//! | [`__ashlhi3`] | `u16 << count` (logical left shift) |
//! | [`__lshrhi3`] | `u16 >> count` (logical right shift) |
//! | [`__ashrhi3`] | `i16 >> count` (arithmetic right shift) |

#![no_std]
#![allow(non_snake_case)]

mod div;
mod mul;
mod shift;

pub use div::{__divhi3, __modhi3, __udivhi3, __umodhi3};
pub use mul::{__mulhi3, __umulhi3};
pub use shift::{__ashlhi3, __ashrhi3, __lshrhi3};
