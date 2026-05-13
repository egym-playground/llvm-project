; RUN: llc -mtriple=mcs51-unknown-none-elf -verify-machineinstrs -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

declare i8 @callee(i8)

; A call clobbers A and R0-R7, so %y must survive via a spill while the
; call result in A is preserved across the reload sequence.
; CHECK-LABEL: spill_caller:
; CHECK:       mov	240, a
; CHECK-NEXT:  push	0
; CHECK:       mov	@r0, a
; CHECK-NEXT:  pop	0
; CHECK-NEXT:  mov	a, 240
; CHECK:       lcall	callee
; CHECK-NEXT:  mov	240, a
; CHECK:       mov	a, @r0
; CHECK-NEXT:  pop	0
; CHECK-NEXT:  mov	r0, a
; CHECK-NEXT:  mov	a, 240
; CHECK-NEXT:  add	a, r0
define i8 @spill_caller(i8 %x, i8 %y) {
entry:
  %r = call i8 @callee(i8 %x)
  %result = add i8 %r, %y
  ret i8 %result
}
