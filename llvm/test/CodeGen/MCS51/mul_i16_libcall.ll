; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

define i16 @mul_i16(i16 %a, i16 %b) {
; CHECK-LABEL: mul_i16:
; CHECK: lcall{{[[:space:]]+}}__mulhi3
  %r = mul i16 %a, %b
  ret i16 %r
}

define i16 @udiv_i16(i16 %a, i16 %b) {
; CHECK-LABEL: udiv_i16:
; CHECK: lcall{{[[:space:]]+}}__udivhi3
  %r = udiv i16 %a, %b
  ret i16 %r
}

define i16 @urem_i16(i16 %a, i16 %b) {
; CHECK-LABEL: urem_i16:
; CHECK: lcall{{[[:space:]]+}}__umodhi3
  %r = urem i16 %a, %b
  ret i16 %r
}

define i16 @sdiv_i16(i16 %a, i16 %b) {
; CHECK-LABEL: sdiv_i16:
; CHECK: lcall{{[[:space:]]+}}__divhi3
  %r = sdiv i16 %a, %b
  ret i16 %r
}

define i16 @srem_i16(i16 %a, i16 %b) {
; CHECK-LABEL: srem_i16:
; CHECK: lcall{{[[:space:]]+}}__modhi3
  %r = srem i16 %a, %b
  ret i16 %r
}

define i16 @shl_i16(i16 %a, i16 %b) {
; CHECK-LABEL: shl_i16:
; CHECK: lcall{{[[:space:]]+}}__ashlhi3
  %r = shl i16 %a, %b
  ret i16 %r
}

define i16 @lshr_i16(i16 %a, i16 %b) {
; CHECK-LABEL: lshr_i16:
; CHECK: lcall{{[[:space:]]+}}__lshrhi3
  %r = lshr i16 %a, %b
  ret i16 %r
}

define i16 @ashr_i16(i16 %a, i16 %b) {
; CHECK-LABEL: ashr_i16:
; CHECK: lcall{{[[:space:]]+}}__ashrhi3
  %r = ashr i16 %a, %b
  ret i16 %r
}
