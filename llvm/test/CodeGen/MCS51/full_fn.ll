; Integration test: complete two-arg i8 function — arg lowering, arithmetic, return.
;
; Verifies the full end-to-end pipeline for a non-trivial leaf function:
;   - i8 arguments arrive in R2/R3 per the MCS51 calling convention
;   - ADD A,Rn folds the second operand into A
;   - Result is returned in A (the canonical i8 return register)
;
; Distinct from two_arg_add.ll (which is a P2-1 unit test); this file acts as
; a P2-5/P2-6 integration smoke-test confirming frame + isel + ABI all cooperate
; for the simplest non-trivial leaf function.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: add_two:
; CHECK:       mov a, r2
; CHECK-NEXT:  add a, r3
; CHECK-NEXT:  ret
define i8 @add_two(i8 %a, i8 %b) {
  %r = add i8 %a, %b
  ret i8 %r
}
