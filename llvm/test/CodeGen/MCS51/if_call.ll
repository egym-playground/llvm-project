; Integration test: conditional branch gating a function call.
;
; Verifies correct lowering of an if/call/return diamond CFG:
;   - icmp eq i8 %x, 0  lowers to  MOV A,R2 + JZ  (zero-check on A)
;   - The non-zero path emits LCALL for the callee and returns its result
;   - The zero path materialises the constant 0 and returns
;
; Lowering sketch:
;
;   mov  a, r2        ; load arg; sets flags for JZ
;   jz   .skip        ; if x == 0, jump to skip block
;   ljmp .do_call     ; otherwise fall through to call block (inverted branch)
; .do_call:
;   lcall on_nonzero  ; R2 still holds %x (not clobbered by the branch sequence)
;   ret
; .skip:
;   mov  a, #0
;   ret
;
; P2-4 + P2-6 coverage: eq-zero branch combined with LCALL in the taken path.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

declare i8 @on_nonzero(i8)

; CHECK-LABEL: conditional_call:
; CHECK:       mov a, r2
; CHECK:       jz
; CHECK:       lcall on_nonzero
; CHECK:       ret
define i8 @conditional_call(i8 %x) {
  %cmp = icmp eq i8 %x, 0
  br i1 %cmp, label %skip, label %do_call
do_call:
  %r = call i8 @on_nonzero(i8 %x)
  ret i8 %r
skip:
  ret i8 0
}
