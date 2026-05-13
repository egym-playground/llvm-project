; RUN: llc -march=mcs51 -filetype=asm < %s | FileCheck %s

; The entry block falls through to %yes, so the emitted conditional branch targets
; the false successor and uses the inverse carry opcode.

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: ult_branch:
; CHECK:      mov{{[[:space:]]+}}a, r2
; CHECK-NEXT: clr{{[[:space:]]+}}c
; CHECK-NEXT: subb{{[[:space:]]+}}a, r3
; CHECK-NEXT: jnc
 define i8 @ult_branch(i8 %a, i8 %b) {
entry:
  %cmp = icmp ult i8 %a, %b
  br i1 %cmp, label %yes, label %no

yes:
  ret i8 1

no:
  ret i8 0
}

; CHECK-LABEL: uge_branch:
; CHECK:      mov{{[[:space:]]+}}a, r2
; CHECK-NEXT: clr{{[[:space:]]+}}c
; CHECK-NEXT: subb{{[[:space:]]+}}a, r3
; CHECK-NEXT: jc
 define i8 @uge_branch(i8 %a, i8 %b) {
entry:
  %cmp = icmp uge i8 %a, %b
  br i1 %cmp, label %yes, label %no

yes:
  ret i8 1

no:
  ret i8 0
}

; CHECK-LABEL: ugt_branch:
; CHECK:      mov{{[[:space:]]+}}a, r3
; CHECK-NEXT: clr{{[[:space:]]+}}c
; CHECK-NEXT: subb{{[[:space:]]+}}a, r2
; CHECK-NEXT: jnc
 define i8 @ugt_branch(i8 %a, i8 %b) {
entry:
  %cmp = icmp ugt i8 %a, %b
  br i1 %cmp, label %yes, label %no

yes:
  ret i8 1

no:
  ret i8 0
}

; CHECK-LABEL: ule_branch:
; CHECK:      mov{{[[:space:]]+}}a, r3
; CHECK-NEXT: clr{{[[:space:]]+}}c
; CHECK-NEXT: subb{{[[:space:]]+}}a, r2
; CHECK-NEXT: jc
 define i8 @ule_branch(i8 %a, i8 %b) {
entry:
  %cmp = icmp ule i8 %a, %b
  br i1 %cmp, label %yes, label %no

yes:
  ret i8 1

no:
  ret i8 0
}
