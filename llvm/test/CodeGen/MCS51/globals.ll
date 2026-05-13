; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
 target triple = "mcs51-unknown-none-elf"

@counter = global i8 0, align 1
@flag = global i8 1, align 1

define i8 @read_counter() {
; CHECK-LABEL: read_counter:
; CHECK: mov dptr, #counter
; CHECK-NEXT: movx a, @dptr
  %v = load i8, ptr @counter
  ret i8 %v
}

define void @inc_counter() {
; CHECK-LABEL: inc_counter:
; CHECK: mov dptr, #counter
; CHECK: movx a, @dptr
; CHECK: inc a
; CHECK: movx @dptr, a
  %v = load i8, ptr @counter
  %n = add i8 %v, 1
  store i8 %n, ptr @counter
  ret void
}

define i8 @read_and_clear() {
; CHECK-LABEL: read_and_clear:
; CHECK: mov dptr, #flag
; CHECK: movx a, @dptr
; CHECK: mov a, #0
; CHECK: movx @dptr, a
  %v = load i8, ptr @flag
  store i8 0, ptr @flag
  ret i8 %v
}
