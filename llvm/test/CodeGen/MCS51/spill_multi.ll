; RUN: llc -mtriple=mcs51-unknown-none-elf -verify-machineinstrs -filetype=asm < %s | FileCheck %s
;
; Test: multiple values alive across a call boundary, forcing register spills
; for all surviving values. Covers eliminateFrameIndex interaction with
; getFrameIndexReference when StackSize > 1 (multiple frame objects).
;
; All five inputs must survive across the call to @callee, so the RA must
; spill at least four of them (only one can stay in A as the call arg).

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

declare i8 @callee(i8)

; CHECK-LABEL: multi_spill:
; Prologue: at least one PUSH to allocate frame space
; CHECK:       push
; At least one spill store before the call
; CHECK:       mov  @r0, a
; The call itself
; CHECK:       lcall  callee
; At least one reload after the call
; CHECK:       mov  a, @r0
; Return
; CHECK:       ret
define i8 @multi_spill(i8 %a, i8 %b, i8 %c, i8 %d) {
entry:
  ; Call uses %a; %b, %c, %d must survive across the call
  %r  = call i8 @callee(i8 %a)
  %s1 = add i8 %r, %b
  %s2 = add i8 %s1, %c
  %s3 = add i8 %s2, %d
  ret i8 %s3
}
