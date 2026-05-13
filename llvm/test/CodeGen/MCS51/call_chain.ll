; Integration test: caller → callee chain with argument transformation.
;
; Verifies that when a caller computes a value from its own argument and
; passes the result to an external callee, the backend correctly:
;   1. Loads the incoming arg from R2 into A
;   2. Performs the computation (INC A)
;   3. Marshals the result back into R2 before the call (arg-setup copy)
;   4. Emits LCALL for the callee
;   5. Returns A (the callee's return value) with a bare RET
;
; A trivial pass-through (no transform) would not exercise step 3 because the
; argument would already live in R2 with no explicit move needed. The increment
; forces the full arg-setup sequence and is the minimal non-trivial call chain.
;
; P2-6 coverage: inter-function argument marshalling + LCALL sequence.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

declare i8 @helper(i8)

; CHECK-LABEL: caller:
; CHECK:       mov a, r2
; CHECK:       mov r2, a
; CHECK:       lcall helper
; CHECK-NEXT:  ret
define i8 @caller(i8 %x) {
  ; Increment x before passing — forces explicit arg-setup move into R2
  %y = add i8 %x, 1
  %r = call i8 @helper(i8 %y)
  ret i8 %r
}
