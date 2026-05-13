/// Logical left shift: `u16 << count` (`u16`).
///
/// Shifts `value` left by `count` bits, filling low bits with zero.  Counts
/// ≥ 16 produce `0`.  Implemented as a counted loop so the backend can lower
/// each single-bit shift to `RLC A` (rotate-left-through-carry).
///
/// # Safety
/// Compiler-generated libcall ABI.  No target-specific hardware requirements.
#[no_mangle]
pub unsafe extern "C" fn __ashlhi3(mut value: u16, mut count: u16) -> u16 {
    if count >= 16 {
        return 0;
    }
    while count > 0 {
        value = value.wrapping_shl(1);
        count -= 1;
    }
    value
}

/// Logical right shift: `u16 >> count` (zero-fill, `u16`).
///
/// Each single-bit step is lowerable to `RRC A` (rotate-right-through-carry
/// with carry pre-cleared).  Counts ≥ 16 produce `0`.
///
/// # Safety
/// Compiler-generated libcall ABI.
#[no_mangle]
pub unsafe extern "C" fn __lshrhi3(mut value: u16, mut count: u16) -> u16 {
    if count >= 16 {
        return 0;
    }
    while count > 0 {
        value >>= 1;
        count -= 1;
    }
    value
}

/// Arithmetic right shift: `i16 >> count` (sign-extend, `i16`).
///
/// Rust's `>>` on a signed integer is an arithmetic shift, so this is a
/// direct counted loop.  Counts ≥ 16 sign-extend to `0` or `-1`.
///
/// # Safety
/// Compiler-generated libcall ABI.
#[no_mangle]
pub unsafe extern "C" fn __ashrhi3(mut value: i16, mut count: u16) -> i16 {
    if count >= 16 {
        return if value < 0 { -1 } else { 0 };
    }
    while count > 0 {
        value >>= 1;
        count -= 1;
    }
    value
}

#[cfg(test)]
mod tests {
    use super::{__ashlhi3, __ashrhi3, __lshrhi3};

    #[test]
    fn left_shift_returns_zero_for_large_counts() {
        assert_eq!(unsafe { __ashlhi3(0x1234, 16) }, 0);
        assert_eq!(unsafe { __ashlhi3(0x1234, 20) }, 0);
    }

    #[test]
    fn logical_right_shift_returns_zero_for_large_counts() {
        assert_eq!(unsafe { __lshrhi3(0x9234, 16) }, 0);
        assert_eq!(unsafe { __lshrhi3(0x9234, 31) }, 0);
    }

    #[test]
    fn arithmetic_right_shift_sign_extends_for_large_counts() {
        assert_eq!(unsafe { __ashrhi3(-2, 16) }, -1);
        assert_eq!(unsafe { __ashrhi3(2, 16) }, 0);
    }
}
