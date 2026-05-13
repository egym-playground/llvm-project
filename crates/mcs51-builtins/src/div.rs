/// Unsigned 16-bit division via restoring binary long division (`u16 ÷ u16 → u16`).
///
/// Processes each of the 16 bits of the dividend from most-significant to
/// least-significant, maintaining a partial remainder.  Division by zero
/// returns `0` (no trap).
///
/// # Safety
/// This is a compiler-generated libcall (`extern "C"`).  Safe to call in
/// isolation; no hardware-specific requirements beyond those of the MCS51
/// target ABI.
#[no_mangle]
pub unsafe extern "C" fn __udivhi3(mut dividend: u16, divisor: u16) -> u16 {
    if divisor == 0 {
        return 0;
    }

    let mut quotient = 0u16;
    let mut remainder = 0u16;
    let mut bit = 16u8;
    while bit > 0 {
        remainder = (remainder << 1) | (dividend >> 15);
        dividend <<= 1;
        quotient <<= 1;
        if remainder >= divisor {
            remainder = remainder.wrapping_sub(divisor);
            quotient |= 1;
        }
        bit -= 1;
    }

    quotient
}

/// Unsigned 16-bit remainder (`u16 % u16 → u16`).
///
/// Returns `dividend - (dividend / divisor) * divisor`.
/// Division by zero returns `0`.
///
/// # Safety
/// Same as [`__udivhi3`].
#[no_mangle]
pub unsafe extern "C" fn __umodhi3(dividend: u16, divisor: u16) -> u16 {
    if divisor == 0 {
        return 0;
    }

    let q = __udivhi3(dividend, divisor);
    dividend.wrapping_sub(q.wrapping_mul(divisor))
}

/// Signed 16-bit division (`i16 ÷ i16 → i16`).
///
/// Determines the result sign from the operand signs, calls [`__udivhi3`]
/// on the absolute values, then negates if the signs differed.
/// Division by zero returns `0`.
///
/// # Safety
/// Same as [`__udivhi3`].
#[no_mangle]
pub unsafe extern "C" fn __divhi3(a: i16, b: i16) -> i16 {
    let neg = (a < 0) ^ (b < 0);
    let ua = if a < 0 {
        0u16.wrapping_sub(a as u16)
    } else {
        a as u16
    };
    let ub = if b < 0 {
        0u16.wrapping_sub(b as u16)
    } else {
        b as u16
    };
    let q = __udivhi3(ua, ub);
    if neg {
        0u16.wrapping_sub(q) as i16
    } else {
        q as i16
    }
}

/// Signed 16-bit remainder (`i16 % i16 → i16`).
///
/// The result sign matches the sign of `a` (dividend), matching C99 truncated
/// division semantics.  Division by zero returns `0`.
///
/// # Safety
/// Same as [`__udivhi3`].
#[no_mangle]
pub unsafe extern "C" fn __modhi3(a: i16, b: i16) -> i16 {
    let ua = if a < 0 {
        0u16.wrapping_sub(a as u16)
    } else {
        a as u16
    };
    let ub = if b < 0 {
        0u16.wrapping_sub(b as u16)
    } else {
        b as u16
    };
    let r = __umodhi3(ua, ub);
    if a < 0 {
        -(r as i16)
    } else {
        r as i16
    }
}
