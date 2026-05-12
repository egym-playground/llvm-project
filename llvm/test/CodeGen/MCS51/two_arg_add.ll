; Test two-register i8 addition: args arrive in R2/R3 per calling convention,
; result must materialise in A (R0 return register).
; P2-1 coverage: copyPhysReg (MOV A,Rn) + ADD A,Rn with two distinct arg regs.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: two_arg_add:
; CHECK:       mov a, r2
; CHECK-NEXT:  add a, r3
; CHECK-NEXT:  ret
define i8 @two_arg_add(i8 %a, i8 %b) {
entry:
  %r = add i8 %a, %b
  ret i8 %r
}
