; Verify binary encodings for i8 arithmetic instructions.
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s -o %t
; RUN: od -A x -t x1z %t | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i8 @add_imm(i8 %a) {
entry:
  %r = add i8 %a, 5
  ret i8 %r
}

define i8 @add_reg(i8 %a, i8 %b) {
entry:
  %r = add i8 %a, %b
  ret i8 %r
}

define i8 @sub_imm(i8 %a) {
entry:
  %r = sub i8 %a, 7
  ret i8 %r
}

define i8 @sub_reg(i8 %a, i8 %b) {
entry:
  %r = sub i8 %a, %b
  ret i8 %r
}

define i8 @and_imm(i8 %a) {
entry:
  %r = and i8 %a, 15
  ret i8 %r
}

define i8 @and_reg(i8 %a, i8 %b) {
entry:
  %r = and i8 %a, %b
  ret i8 %r
}

define i8 @or_imm(i8 %a) {
entry:
  %r = or i8 %a, 3
  ret i8 %r
}

define i8 @or_reg(i8 %a, i8 %b) {
entry:
  %r = or i8 %a, %b
  ret i8 %r
}

define i8 @xor_imm(i8 %a) {
entry:
  %r = xor i8 %a, 170
  ret i8 %r
}

define i8 @xor_reg(i8 %a, i8 %b) {
entry:
  %r = xor i8 %a, %b
  ret i8 %r
}

define i8 @inc_a(i8 %a) {
entry:
  %r = add i8 %a, 1
  ret i8 %r
}

define i8 @dec_a(i8 %a) {
entry:
  %r = sub i8 %a, 1
  ret i8 %r
}

; CHECK: ea 24 05 22 ea 2b 22 ea c3 94 07 22
; CHECK: ea c3 9b 22 ea 54 0f 22 ea 5b 22 ea 44 03 22 ea
; CHECK: 4b 22 ea 64 aa 22 ea 6b 22 ea 04 22 ea 14 22
