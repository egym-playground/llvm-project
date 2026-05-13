; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

declare i8 @external_fn(i8)
declare i16 @external_i16(i16)

; CHECK-LABEL: simple_call:
; CHECK:       lcall external_fn
; CHECK-NEXT:  ret
define i8 @simple_call(i8 %x) {
entry:
  %result = call i8 @external_fn(i8 %x)
  ret i8 %result
}

; CHECK-LABEL: two_arg_call:
; CHECK:       add a, r3
; CHECK:       mov r2, a
; CHECK:       lcall external_fn
; CHECK-NEXT:  ret
define i8 @two_arg_call(i8 %a, i8 %b) {
entry:
  %sum = add i8 %a, %b
  %result = call i8 @external_fn(i8 %sum)
  ret i8 %result
}

; CHECK-LABEL: call_i16:
; CHECK:       lcall external_i16
; CHECK-NEXT:  ret
define i16 @call_i16(i16 %x) {
entry:
  %result = call i16 @external_i16(i16 %x)
  ret i16 %result
}
