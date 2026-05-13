; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; Register argument: value in R2 → DPL; DPH must be zeroed.
; CHECK-LABEL: zero_extend_i8:
; CHECK: mov{{[[:space:]]+}}a, 2
; CHECK: mov{{[[:space:]]+}}130, a
; CHECK: mov{{[[:space:]]+}}a, #0
; CHECK: mov{{[[:space:]]+}}131, a

define i16 @zero_extend_i8(i8 %x) {
entry:
  %r = zext i8 %x to i16
  ret i16 %r
}

; Constant 0xFF → 0x00FF.  Constant-folded: DPTR loaded with 255.
; CHECK-LABEL: zext_max_byte:
; CHECK: mov{{[[:space:]]+}}dptr, #255

define i16 @zext_max_byte() {
entry:
  %r = zext i8 255 to i16
  ret i16 %r
}

; Constant 0x00 → 0x0000.
; CHECK-LABEL: zext_zero_const:
; CHECK: mov{{[[:space:]]+}}dptr, #0

define i16 @zext_zero_const() {
entry:
  %r = zext i8 0 to i16
  ret i16 %r
}
