; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s
;
; Prototype note: indirect calls currently lower to a tail-jump sequence via
; DPTR + `jmp @a+dptr`, so this test only checks that lowering succeeds and
; emits the expected dispatch instructions.
;
; CHECK-LABEL: call_via_ptr:
; CHECK:       mov a, r0
; CHECK-NEXT:  mov r7, a
; CHECK-NEXT:  mov r6, a
; CHECK-NEXT:  mov 131, r6
; CHECK-NEXT:  mov 130, r7
; CHECK-NEXT:  mov a, #0
; CHECK-NEXT:  jmp @a+dptr

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i8 @call_via_ptr(ptr %fp, i8 %arg) {
entry:
  %r = call i8 %fp(i8 %arg)
  ret i8 %r
}
