; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: add16:
; CHECK: add a, #2
; CHECK: addc a, #1
define i16 @add16(i16 %a) {
entry:
  %r = add i16 %a, 258
  ret i16 %r
}

; CHECK-LABEL: sub16:
; CHECK: add a, #252
; CHECK: addc a, #252
define i16 @sub16(i16 %a) {
entry:
  %r = sub i16 %a, 772
  ret i16 %r
}

; CHECK-LABEL: add16_reg:
; CHECK: add a, r0
; CHECK: addc a, r1
define i16 @add16_reg(i16 %a, i16 %b) {
entry:
  %r = add i16 %a, %b
  ret i16 %r
}

; CHECK-LABEL: sub16_reg:
; CHECK: clr c
; CHECK: subb a, r0
; CHECK: subb a, r1
define i16 @sub16_reg(i16 %a, i16 %b) {
entry:
  %r = sub i16 %a, %b
  ret i16 %r
}
