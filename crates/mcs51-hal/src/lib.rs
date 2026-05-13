//! Hardware Abstraction Layer for MCS51 (8051) microcontrollers.
//!
//! Provides GPIO, UART, and critical-section primitives for the
//! Silicon Labs C8051F410 and compatible 8051 derivatives.
#![no_std]
#![doc(html_root_url = "https://docs.rs/mcs51-hal")]

pub mod atomic;
pub mod gpio;
pub mod uart;
