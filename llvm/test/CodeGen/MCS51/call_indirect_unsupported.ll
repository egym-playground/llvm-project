; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s
;
; Historical regression name kept to ensure the old fatal path stays gone.
;
; CHECK-LABEL: call_indirect:
; CHECK:       mov 131, r6
; CHECK:       mov 130, r7
; CHECK:       jmp @a+dptr

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

define i8 @call_indirect(ptr %fn, i8 %x) {
entry:
  %result = call i8 %fn(i8 %x)
  ret i8 %result
}
