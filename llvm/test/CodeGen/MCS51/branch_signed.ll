; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: branch_slt:
; CHECK:       mov{{[[:space:]]+}}a, r2
; CHECK-NEXT:  clr{{[[:space:]]+}}c
; CHECK-NEXT:  subb{{[[:space:]]+}}a, r3
; CHECK:       jb
; CHECK:       jnb
; CHECK:       ljmp
define i8 @branch_slt(i8 %a, i8 %b) {
entry:
  %cmp = icmp slt i8 %a, %b
  br i1 %cmp, label %true, label %false

true:
  ret i8 1

false:
  ret i8 0
}

; CHECK-LABEL: branch_sgt:
; CHECK:       mov{{[[:space:]]+}}a, r3
; CHECK-NEXT:  clr{{[[:space:]]+}}c
; CHECK-NEXT:  subb{{[[:space:]]+}}a, r2
define i8 @branch_sgt(i8 %a, i8 %b) {
entry:
  %cmp = icmp sgt i8 %a, %b
  br i1 %cmp, label %true, label %false

true:
  ret i8 1

false:
  ret i8 0
}

; CHECK-LABEL: branch_sle:
; CHECK:       mov{{[[:space:]]+}}a, r3
; CHECK-NEXT:  clr{{[[:space:]]+}}c
; CHECK-NEXT:  subb{{[[:space:]]+}}a, r2
; CHECK:       jb
; CHECK:       jnb
; CHECK:       ljmp
define i8 @branch_sle(i8 %a, i8 %b) {
entry:
  %cmp = icmp sle i8 %a, %b
  br i1 %cmp, label %true, label %false

true:
  ret i8 1

false:
  ret i8 0
}

; CHECK-LABEL: branch_sge:
; CHECK:       mov{{[[:space:]]+}}a, r2
; CHECK-NEXT:  clr{{[[:space:]]+}}c
; CHECK-NEXT:  subb{{[[:space:]]+}}a, r3
; CHECK:       jb
; CHECK:       jnb
; CHECK:       ljmp
define i8 @branch_sge(i8 %a, i8 %b) {
entry:
  %cmp = icmp sge i8 %a, %b
  br i1 %cmp, label %true, label %false

true:
  ret i8 1

false:
  ret i8 0
}
