; MCS51 e2e: i16 multiply via __mulhi3 builtin. Returns 42 = 3*14 in ACC.
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

define internal i16 @lhs() {
  ret i16 3
}

define internal i16 @rhs() {
  ret i16 14
}

define i8 @main() {
  %a = call i16 @lhs()
  %b = call i16 @rhs()
  %r16 = mul i16 %a, %b
  %r8 = trunc i16 %r16 to i8
  ret i8 %r8
}
