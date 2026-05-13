; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

declare i8 @extern_seven(i8, i8, i8, i8, i8, i8, i8)

; 7 args: R2-R7 hold first 6, 7th goes on stack.
define i8 @seven_args(i8 %a, i8 %b, i8 %c, i8 %d, i8 %e, i8 %f, i8 %g) {
entry:
  ; CHECK-LABEL: seven_args:
  ; CHECK: add	a, #252
  ; CHECK-NEXT: mov	r0, a
  ; CHECK-NEXT: mov	a, @r0
  %sum = add i8 %a, %g
  ret i8 %sum
}

define i8 @call_seven() {
entry:
  ; CHECK-LABEL: call_seven:
  ; CHECK: push	b
  ; CHECK: lcall	extern_seven
  ; CHECK: mov	a, 129
  ; CHECK-NEXT: add	a, #255
  %res = call i8 @extern_seven(i8 1, i8 2, i8 3, i8 4, i8 5, i8 6, i8 7)
  ret i8 %res
}
