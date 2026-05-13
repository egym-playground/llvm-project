; RUN: llc -march=mcs51 -filetype=asm < %s | FileCheck %s

; The entry block falls through to %yes, so the emitted conditional branch targets
; the false successor and uses jz for the != test.

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: branch_ne_imm:
; CHECK: mov{{[[:space:]]+}}a, r2
; CHECK-NEXT: xrl{{[[:space:]]+}}a, #5
; CHECK-NEXT: jz
 define i8 @branch_ne_imm(i8 %x) {
entry:
  %cmp = icmp ne i8 %x, 5
  br i1 %cmp, label %yes, label %no

yes:
  ret i8 1

no:
  ret i8 0
}
