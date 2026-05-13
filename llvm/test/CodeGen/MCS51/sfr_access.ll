; RUN: llc -march=mcs51 -mcpu=c8051f410 -filetype=asm < %s 2>&1 | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; CHECK-NOT: not a recognized processor

; Test that storing to ACC SFR (0xE0) keeps the direct-address store.
; CHECK-LABEL: store_to_acc:
define void @store_to_acc(i8 %val) {
entry:
  ; CHECK: mov	a, r2
  ; CHECK-NEXT: mov	224, a
  store i8 %val, ptr inttoptr (i16 224 to ptr)
  ret void
}

; Test that loading from P0 SFR (0x80) keeps the direct-address load.
; CHECK-LABEL: read_port:
define i8 @read_port() {
entry:
  ; CHECK: mov	a, 128
  ; CHECK-NEXT: ret
  %v = load i8, ptr inttoptr (i16 128 to ptr)
  ret i8 %v
}
