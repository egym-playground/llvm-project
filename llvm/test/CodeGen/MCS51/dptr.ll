; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i16 @get_dptr() {
  ret i16 1234
}
; CHECK-LABEL: get_dptr:
; CHECK: mov dptr, #1234

define i8 @load_xdata() {
  %p = inttoptr i16 4660 to i8 addrspace(0)*
  %v = load i8, i8 addrspace(0)* %p
  ret i8 %v
}
; CHECK-LABEL: load_xdata:
; CHECK: mov dptr, #4660
; CHECK-NEXT: movx a, @dptr

define i8 @load_xdata_next() {
  %p = inttoptr i16 4660 to i8 addrspace(0)*
  %q = getelementptr i8, i8 addrspace(0)* %p, i16 1
  %v = load i8, i8 addrspace(0)* %q
  ret i8 %v
}
; CHECK-LABEL: load_xdata_next:
; CHECK: mov dptr, #4661
; CHECK-NEXT: movx a, @dptr

define void @store_xdata() {
  %p = inttoptr i16 4660 to i8 addrspace(0)*
  store i8 42, i8 addrspace(0)* %p
  ret void
}
; CHECK-LABEL: store_xdata:
; CHECK: mov a, #42
; CHECK: mov dptr, #4660
; CHECK-NEXT: movx @dptr, a
