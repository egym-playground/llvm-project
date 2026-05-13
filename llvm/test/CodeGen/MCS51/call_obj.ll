; Verify binary encodings for direct LCALL.
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s -o %t
; RUN: od -A x -t x1z %t | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

declare i8 @callee(i8)

define i8 @caller(i8 %x) {
entry:
  %result = call i8 @callee(i8 %x)
  ret i8 %result
}

; CHECK: 12 00 00 22
