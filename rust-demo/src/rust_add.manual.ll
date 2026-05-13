; Manually crafted IR equivalent to:
; #[no_mangle] pub extern "C" fn rust_add(a: u8, b: u8) -> u8 { a.wrapping_add(b) }
; (This represents what rustc would emit once MCS51 arch is registered in rustc)

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

define i8 @rust_add(i8 %a, i8 %b) {
entry:
  %r = add i8 %a, %b
  ret i8 %r
}
