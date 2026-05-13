//! Host-side property tests for mcs51-builtins arithmetic functions.
use mcs51_builtins::*;

macro_rules! call {
    ($fn:ident ( $($arg:expr),+ )) => {
        unsafe { $fn($($arg),+) }
    };
}

proptest::proptest! {
    #[test]
    fn umulhi3_agrees_with_native(a: u16, b: u16) {
        proptest::prop_assert_eq!(call!(__umulhi3(a, b)), a.wrapping_mul(b));
    }

    #[test]
    fn umulhi3_commutative(a: u16, b: u16) {
        proptest::prop_assert_eq!(call!(__umulhi3(a, b)), call!(__umulhi3(b, a)));
    }

    #[test]
    fn umulhi3_zero(a: u16) {
        proptest::prop_assert_eq!(call!(__umulhi3(a, 0)), 0u16);
        proptest::prop_assert_eq!(call!(__umulhi3(0, a)), 0u16);
    }

    #[test]
    fn umulhi3_one(a: u16) {
        proptest::prop_assert_eq!(call!(__umulhi3(a, 1)), a);
        proptest::prop_assert_eq!(call!(__umulhi3(1, a)), a);
    }

    #[test]
    fn mulhi3_agrees_with_native(a: i16, b: i16) {
        proptest::prop_assert_eq!(call!(__mulhi3(a, b)), a.wrapping_mul(b));
    }

    #[test]
    fn udivhi3_agrees(a: u16, b in 1u16..=u16::MAX) {
        proptest::prop_assert_eq!(call!(__udivhi3(a, b)), a / b);
    }

    #[test]
    fn umodhi3_agrees(a: u16, b in 1u16..=u16::MAX) {
        proptest::prop_assert_eq!(call!(__umodhi3(a, b)), a % b);
    }

    #[test]
    fn udiv_identity(a: u16, b in 1u16..=u16::MAX) {
        let q = call!(__udivhi3(a, b));
        let r = call!(__umodhi3(a, b));
        proptest::prop_assert_eq!(q.wrapping_mul(b).wrapping_add(r), a);
    }

    #[test]
    fn udiv_by_zero_returns_zero(a: u16) {
        proptest::prop_assert_eq!(call!(__udivhi3(a, 0u16)), 0u16);
    }

    #[test]
    fn divhi3_agrees(a: i16, b: i16) {
        proptest::prop_assume!(b != 0);
        proptest::prop_assume!(!(a == i16::MIN && b == -1));
        proptest::prop_assert_eq!(call!(__divhi3(a, b)), a / b);
    }

    #[test]
    fn modhi3_agrees(a: i16, b: i16) {
        proptest::prop_assume!(b != 0);
        proptest::prop_assume!(!(a == i16::MIN && b == -1));
        proptest::prop_assert_eq!(call!(__modhi3(a, b)), a % b);
    }

    #[test]
    fn sdiv_identity(a: i16, b: i16) {
        proptest::prop_assume!(b != 0);
        proptest::prop_assume!(!(a == i16::MIN && b == -1));
        let q = call!(__divhi3(a, b));
        let r = call!(__modhi3(a, b));
        proptest::prop_assert_eq!(q.wrapping_mul(b).wrapping_add(r), a);
    }

    #[test]
    fn divhi3_by_zero_returns_zero(a: i16) {
        proptest::prop_assert_eq!(call!(__divhi3(a, 0i16)), 0i16);
    }

    #[test]
    fn modhi3_by_zero_returns_zero(a: i16) {
        proptest::prop_assert_eq!(call!(__modhi3(a, 0i16)), 0i16);
    }

    #[test]
    fn ashlhi3_agrees(a: u16, n in 0u16..16) {
        proptest::prop_assert_eq!(call!(__ashlhi3(a, n)), a.wrapping_shl(n as u32));
    }

    #[test]
    fn lshrhi3_agrees(a: u16, n in 0u16..16) {
        proptest::prop_assert_eq!(call!(__lshrhi3(a, n)), a.wrapping_shr(n as u32));
    }

    #[test]
    fn ashrhi3_agrees(a: i16, n in 0u16..16) {
        proptest::prop_assert_eq!(call!(__ashrhi3(a, n)), a.wrapping_shr(n as u32));
    }

    #[test]
    fn shift_zero_noop(a: u16) {
        proptest::prop_assert_eq!(call!(__ashlhi3(a, 0u16)), a);
        proptest::prop_assert_eq!(call!(__lshrhi3(a, 0u16)), a);
    }
}
