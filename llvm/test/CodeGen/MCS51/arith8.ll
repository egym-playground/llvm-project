; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i8 @add_imm(i8 %a) {
entry:
  %r = add i8 %a, 5
  ret i8 %r
}
; CHECK-LABEL: add_imm:
; CHECK: add a, #5

define i8 @add_reg(i8 %a, i8 %b) {
entry:
  %r = add i8 %a, %b
  ret i8 %r
}
; CHECK-LABEL: add_reg:
; CHECK: add a, r{{[0-7]}}

define i8 @sub_imm(i8 %a) {
entry:
  %r = sub i8 %a, 7
  ret i8 %r
}
; CHECK-LABEL: sub_imm:
; CHECK: mov a, r2
; CHECK-NEXT: clr c
; CHECK-NEXT: subb a, #7

define i8 @sub_reg(i8 %a, i8 %b) {
entry:
  %r = sub i8 %a, %b
  ret i8 %r
}
; CHECK-LABEL: sub_reg:
; CHECK: mov a, r2
; CHECK-NEXT: clr c
; CHECK-NEXT: subb a, r{{[0-7]}}

define i8 @and_imm(i8 %a) {
entry:
  %r = and i8 %a, 15
  ret i8 %r
}
; CHECK-LABEL: and_imm:
; CHECK: anl a, #15

define i8 @and_reg(i8 %a, i8 %b) {
entry:
  %r = and i8 %a, %b
  ret i8 %r
}
; CHECK-LABEL: and_reg:
; CHECK: anl a, r{{[0-7]}}

define i8 @or_imm(i8 %a) {
entry:
  %r = or i8 %a, 3
  ret i8 %r
}
; CHECK-LABEL: or_imm:
; CHECK: orl a, #3

define i8 @or_reg(i8 %a, i8 %b) {
entry:
  %r = or i8 %a, %b
  ret i8 %r
}
; CHECK-LABEL: or_reg:
; CHECK: orl a, r{{[0-7]}}

define i8 @xor_imm(i8 %a) {
entry:
  %r = xor i8 %a, 170
  ret i8 %r
}
; CHECK-LABEL: xor_imm:
; CHECK: xrl a, #170

define i8 @xor_reg(i8 %a, i8 %b) {
entry:
  %r = xor i8 %a, %b
  ret i8 %r
}
; CHECK-LABEL: xor_reg:
; CHECK: xrl a, r{{[0-7]}}

define i8 @inc_a(i8 %a) {
entry:
  %r = add i8 %a, 1
  ret i8 %r
}
; CHECK-LABEL: inc_a:
; CHECK: inc a

define i8 @dec_a(i8 %a) {
entry:
  %r = sub i8 %a, 1
  ret i8 %r
}
; CHECK-LABEL: dec_a:
; CHECK: dec a
