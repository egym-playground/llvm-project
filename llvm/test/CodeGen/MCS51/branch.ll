; Test basic branches
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: unconditional_br:
; CHECK: ljmp
 define void @unconditional_br() {
 entry:
   br label %loop

 loop:
   br label %loop
 }

; CHECK-LABEL: branch_eq_zero:
; CHECK: mov	a, r2
; CHECK-NEXT: jnz
; CHECK-NEXT: ljmp
 define i8 @branch_eq_zero(i8 %x) {
 entry:
   %cmp = icmp eq i8 %x, 0
   br i1 %cmp, label %yes, label %no

 yes:
   ret i8 1

 no:
   ret i8 0
 }
