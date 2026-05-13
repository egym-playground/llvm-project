; Test xdata memory load/store via MOVX @DPTR
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
 target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: xdata_load:
; CHECK: mov dptr
; CHECK: movx a, @dptr
define i8 @xdata_load() {
  %ptr = inttoptr i16 4096 to ptr addrspace(2)
  %val = load i8, ptr addrspace(2) %ptr
  ret i8 %val
}

; CHECK-LABEL: xdata_store:
; CHECK: mov dptr
; CHECK: movx @dptr, a
define void @xdata_store(i8 %val) {
  %ptr = inttoptr i16 4096 to ptr addrspace(2)
  store i8 %val, ptr addrspace(2) %ptr
  ret void
}

; CHECK-LABEL: xdata_load_ptr:
; CHECK: movx a, @dptr
define i8 @xdata_load_ptr(ptr addrspace(2) %ptr) {
  %val = load i8, ptr addrspace(2) %ptr
  ret i8 %val
}

; CHECK-LABEL: xdata_store_ptr:
; CHECK: movx @dptr, a
define void @xdata_store_ptr(ptr addrspace(2) %ptr, i8 %val) {
  store i8 %val, ptr addrspace(2) %ptr
  ret void
}

; CHECK-LABEL: xdata_zextload_ptr:
; CHECK: movx a, @dptr
define i16 @xdata_zextload_ptr(ptr addrspace(2) %ptr) {
  %val = load i8, ptr addrspace(2) %ptr
  %ext = zext i8 %val to i16
  ret i16 %ext
}

