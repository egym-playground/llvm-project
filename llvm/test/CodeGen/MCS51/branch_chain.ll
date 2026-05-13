; Test multi-block if/else control flow with an eq-zero branch.
;
; Lowering of  icmp eq %x, 0  + branch:
;
;   mov  a, r2      ; load arg into A (also sets up the register-based EQ test)
;   jnz  .nonzero   ; if A != 0 jump to nonzero block (A still valid there)
;   ljmp .zero      ; fall to zero block via LJMP
;
; .zero:
;   mov  a, #99     ; load constant return value
;   (fall-through)
; .nonzero:
;   ret             ; A holds either 99 (zero path) or original x (nonzero path)
;
; This verifies two things:
;  1. The eq-zero branch uses JNZ+LJMP (inverted sense: skip zero block if nonzero).
;  2. The zero block's constant is materialised with MOV A,#imm before the shared
;     ret — the compiler correctly threads A through the fall-through path.
;
; P2-4 coverage: eq-zero if/else multi-block CFG.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: if_else:
; CHECK:       mov  a, r2
; CHECK-NEXT:  jnz
; CHECK-NEXT:  ljmp
; CHECK:       mov  a, #99
; CHECK:       ret
define i8 @if_else(i8 %x) {
entry:
  %cmp = icmp eq i8 %x, 0
  br i1 %cmp, label %zero, label %nonzero
zero:
  ret i8 99
nonzero:
  ret i8 %x
}
