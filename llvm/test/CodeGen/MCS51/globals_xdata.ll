; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
 target triple = "mcs51-unknown-none-elf"

@xbuf_raw = addrspace(2) global i8 0, align 1

define i8 @read_xdata() {
; CHECK-LABEL: read_xdata:
; CHECK: mov dptr, #xbuf_raw
; CHECK-NEXT: movx a, @dptr
  %v = load i8, ptr addrspace(2) @xbuf_raw
  ret i8 %v
}

define void @write_xdata(i8 %v) {
; CHECK-LABEL: write_xdata:
; CHECK: mov dptr, #xbuf_raw
; CHECK: movx @dptr, a
  store i8 %v, ptr addrspace(2) @xbuf_raw
  ret void
}
