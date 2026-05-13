; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: mul_i8:
; CHECK: mul{{[[:space:]]+}}ab
define i8 @mul_i8(i8 %a, i8 %b) {
  %r = mul i8 %a, %b
  ret i8 %r
}
