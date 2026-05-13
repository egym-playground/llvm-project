; RUN: llc -mtriple=mcs51-unknown-none-elf -verify-machineinstrs -filetype=asm < %s | FileCheck %s
;
; CHECK-LABEL: jump_ptr:
; CHECK:       mov 131, r6
; CHECK-NEXT:  mov 130, r7
; CHECK-NEXT:  mov a, #0
; CHECK-NEXT:  jmp @a+dptr

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define void @jump_ptr(ptr %dest) {
entry:
  indirectbr ptr %dest, [label %bb1, label %bb2]

bb1:
  ret void

bb2:
  ret void
}
