//! UART HAL — thin re-export over [`mcs51_rt::uart`].
//!
//! Forwards [`write_byte`], [`write_bytes`], and [`print_u16`] from the
//! `mcs51-rt` BSP crate.  See that module for full documentation, including
//! initialization requirements (SCON, TMOD, TH1 must be configured before
//! calling any of these functions).

pub use mcs51_rt::uart::{print_u16, write_byte, write_bytes};
