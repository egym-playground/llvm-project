; Test icmp-ne branch lowering.
;
; The MCS51 has no single "branch-if-not-equal" instruction that takes two
; register operands.  The backend lowers  icmp ne %x, %y  by XOR-ing the two
; values into A (result == 0 iff equal) then branching with JZ/LJMP:
;
;   mov  a, r2      ; load first arg
;   xrl  a, r3      ; A = x ^ y  (zero iff x == y)
;   jz   .no        ; skip "ne-taken" block when equal
;   ljmp .yes       ; jump to ne-taken block
;
; This is deliberately different from the JNZ sketch in the test plan; the
; actual lowering is correct — use FileCheck patterns that match reality.
;
; P2-4 coverage: icmp-ne → XRL+JZ branch sequence.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: ne_branch:
; CHECK:       mov  a, r2
; CHECK-NEXT:  xrl  a, r3
; CHECK-NEXT:  jz
; CHECK-NEXT:  ljmp
define i8 @ne_branch(i8 %x, i8 %y) {
entry:
  %cmp = icmp ne i8 %x, %y
  br i1 %cmp, label %yes, label %no
yes:
  ret i8 1
no:
  ret i8 0
}
