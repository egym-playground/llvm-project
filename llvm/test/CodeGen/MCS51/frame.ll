; Test frame lowering with local variables.
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm -o - %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: local_var:
; 129 decimal = 0x81 SP SFR, 240 decimal = 0xF0 B SFR, 0 decimal = 0x00 R0 direct address.
; CHECK: mov	a, 129
; CHECK: add	a, #1
; CHECK: mov	129, a
; CHECK: mov	a, r2
; CHECK: mov	240, a
; CHECK: push	0
; CHECK: mov	a, 129
; CHECK: add	a, #255
; CHECK: mov	r0, a
; CHECK: mov	a, 240
; CHECK: mov	@r0, a
; CHECK: pop	0
; CHECK: mov	240, a
; CHECK: mov	a, 129
; CHECK: add	a, #255
; CHECK: mov	129, a
; CHECK: mov	a, 240
; CHECK: ret

define i8 @local_var(i8 %x) {
  %local = alloca i8
  store i8 %x, ptr %local
  %val = load i8, ptr %local
  ret i8 %val
}

; CHECK-LABEL: load_local:
; 240 decimal = 0xF0 B SFR scratch slot, 129 decimal = 0x81 SP SFR, 0 decimal = 0x00 R0 direct address.
; CHECK: mov	a, #7
; CHECK: mov	240, a
; CHECK: push	0
; CHECK: mov	a, 129
; CHECK: add	a, #255
; CHECK: mov	r0, a
; CHECK: mov	a, 240
; CHECK: mov	@r0, a
; CHECK: pop	0
; CHECK: push	0
; CHECK: mov	a, 129
; CHECK: add	a, #255
; CHECK: mov	r0, a
; CHECK: mov	a, @r0
; CHECK: pop	0
; CHECK: add	a, r2
; CHECK: mov	240, a
; CHECK: mov	a, 129
; CHECK: add	a, #255
; CHECK: mov	129, a
; CHECK: mov	a, 240
; CHECK: ret

define i8 @load_local(i8 %x) {
  %local = alloca i8
  store volatile i8 7, ptr %local
  %val = load volatile i8, ptr %local
  %sum = add i8 %val, %x
  ret i8 %sum
}

; CHECK-LABEL: two_locals:
; 129 decimal = 0x81 SP SFR and 240 decimal = 0xF0 B SFR scratch slot.
; CHECK: mov	a, 129
; CHECK: add	a, #2
; CHECK: mov	129, a
; CHECK: add	a, #254
; CHECK: add	a, #255
; CHECK: mov	240, a
; CHECK: mov	a, 129
; CHECK: add	a, #254
; CHECK: mov	129, a
; CHECK: mov	a, 240
; CHECK: ret

define i8 @two_locals(i8 %x) {
  %a = alloca i8
  %b = alloca i8
  store volatile i8 %x, ptr %a
  store volatile i8 9, ptr %b
  %vb = load volatile i8, ptr %b
  ret i8 %vb
}
