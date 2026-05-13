; Test idata memory load/store
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: load_indirect:
; CHECK: mov a, @r0
define i8 @load_indirect(i8* %ptr) {
  %val = load i8, i8* %ptr
  ret i8 %val
}

; CHECK-LABEL: store_indirect:
; CHECK: mov @r0, a
define void @store_indirect(i8* %ptr, i8 %val) {
  store i8 %val, i8* %ptr
  ret void
}

; CHECK-LABEL: load_direct:
; CHECK: mov a, 32
define i8 @load_direct() {
  %val = load i8, i8* inttoptr (i16 32 to i8*)
  ret i8 %val
}

; CHECK-LABEL: store_direct:
; CHECK: mov 32, a
define void @store_direct(i8 %val) {
  store i8 %val, i8* inttoptr (i16 32 to i8*)
  ret void
}
