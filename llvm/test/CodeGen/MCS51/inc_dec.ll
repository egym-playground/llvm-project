; Test INC A / DEC A instruction selection.
; add i8 %x, 1  must lower to INC A (not ADD A,#1).
; sub i8 %x, 1  must lower to DEC A (not SUBB A,#1).
; These are separate peephole patterns from the general add/sub paths.
;
; P2-1 coverage: INC A and DEC A peephole/direct patterns.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: inc:
; CHECK:       mov a, r2
; CHECK-NEXT:  inc a
; CHECK-NEXT:  ret
define i8 @inc(i8 %x) {
  %r = add i8 %x, 1
  ret i8 %r
}

; CHECK-LABEL: dec:
; CHECK:       mov a, r2
; CHECK-NEXT:  dec a
; CHECK-NEXT:  ret
define i8 @dec(i8 %x) {
  %r = sub i8 %x, 1
  ret i8 %r
}
