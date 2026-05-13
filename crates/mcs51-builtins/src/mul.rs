/// Unsigned 16-bit multiply, result truncated to 16 bits (`u16 × u16 → u16`).
///
/// Uses the same schoolbook decomposition as the hardware-friendly version,
/// but computes each 8×8 partial product with a shift/add helper so the code
/// never emits an `i16 mul` that could recurse back into `__mulhi3` at `-O0`.
///
/// ```text
/// result = a_lo*b_lo + ((a_lo*b_hi + a_hi*b_lo) << 8)
/// ```
///
/// The high cross-term `a_hi*b_hi` is dropped because it only contributes
/// to bits 16+ which are truncated by the `u16` return type.
#[inline]
fn mul_u8_wide(a: u8, mut b: u8) -> u16 {
    let mut accum = 0u16;
    let mut multiplicand = a as u16;
    while b != 0 {
        if (b & 1) != 0 {
            accum = accum.wrapping_add(multiplicand);
        }
        multiplicand = multiplicand.wrapping_add(multiplicand);
        b >>= 1;
    }
    accum
}

/// # Safety
/// This is a compiler-generated libcall ABI (`extern "C"`).
#[no_mangle]
pub unsafe extern "C" fn __umulhi3(a: u16, b: u16) -> u16 {
    let a_lo = a as u8;
    let a_hi = (a >> 8) as u8;
    let b_lo = b as u8;
    let b_hi = (b >> 8) as u8;

    let lo_lo = mul_u8_wide(a_lo, b_lo);
    let cross_a_lo_b_hi = mul_u8_wide(a_lo, b_hi) as u8;
    let cross_a_hi_b_lo = mul_u8_wide(a_hi, b_lo) as u8;
    let cross = (cross_a_lo_b_hi as u16).wrapping_add(cross_a_hi_b_lo as u16);

    lo_lo.wrapping_add(cross << 8)
}

/// Signed 16-bit multiply, wrapping two's complement (`i16 × i16 → i16`).
///
/// Sign correction is implicit: delegates to [`__umulhi3`] with the operands
/// reinterpreted as `u16`.  Two's complement wrapping multiplication is
/// identical for signed and unsigned.
///
/// # Safety
/// Same requirements as [`__umulhi3`].
#[no_mangle]
pub unsafe extern "C" fn __mulhi3(a: i16, b: i16) -> i16 {
    __umulhi3(a as u16, b as u16) as i16
}

#[cfg(test)]
mod tests {
    use super::{__mulhi3, __umulhi3, mul_u8_wide};

    #[test]
    fn mul_u8_wide_matches_full_precision_product() {
        assert_eq!(mul_u8_wide(0x12, 0x34), 0x03A8);
        assert_eq!(mul_u8_wide(0xFF, 0x02), 0x01FE);
    }

    #[test]
    fn umulhi3_matches_wrapping_u16_multiply() {
        assert_eq!(unsafe { __umulhi3(0x1234, 0x0020) }, 0x4680);
        assert_eq!(unsafe { __umulhi3(0xFFFF, 0xFFFF) }, 0x0001);
    }

    #[test]
    fn mulhi3_matches_wrapping_i16_multiply() {
        assert_eq!(unsafe { __mulhi3(-2, 3) }, -6);
        assert_eq!(unsafe { __mulhi3(-32768, 2) }, 0);
    }
}
