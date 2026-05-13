; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s | od -An -tx1 | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i8 @uge_imm_obj(i8 %a) {
  %cmp = icmp uge i8 %a, 10
  br i1 %cmp, label %yes, label %no

yes:
  ret i8 1

no:
  ret i8 0
}
; CHECK: c3 94 0a 40

define i8 @ult_reg_obj(i8 %a, i8 %b) {
  %cmp = icmp ult i8 %a, %b
  br i1 %cmp, label %yes, label %no

yes:
  ret i8 1

no:
  ret i8 0
}
; CHECK: c3 9b 50
