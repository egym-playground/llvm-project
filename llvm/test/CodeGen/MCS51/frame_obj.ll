; Verify binary encodings for stack frame lowering with local bytes.
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s -o - | od -An -v -tx1 | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i8 @local_var(i8 %x) {
  %local = alloca i8
  store i8 %x, ptr %local
  %val = load i8, ptr %local
  ret i8 %val
}

define i8 @load_local(i8 %x) {
  %local = alloca i8
  store volatile i8 7, ptr %local
  %val = load volatile i8, ptr %local
  %sum = add i8 %val, %x
  ret i8 %sum
}

define i8 @two_locals(i8 %x) {
  %a = alloca i8
  %b = alloca i8
  store volatile i8 %x, ptr %a
  store volatile i8 9, ptr %b
  %vb = load volatile i8, ptr %b
  ret i8 %vb
}

; CHECK: e5 81 24 01 f5 81 ea f5 f0 c0 00 e5
; CHECK: 81 24 ff f8 e5 f0 f6 d0 00 f5 f0 e5 81 24 ff f5
; CHECK: 81 e5 f0 22
; CHECK: e5 81 24 01 f5 81 74 07 f5 f0 c0 00
; CHECK: e5 81 24 ff f8 e5 f0 f6 d0 00 c0 00 e5 81 24 ff
; CHECK: f8 e6 d0 00 2a f5 f0 e5 81 24 ff f5 81 e5 f0 22
; CHECK: e5 81 24 02 f5 81 ea f5 f0 c0 00 e5 81 24 fe f8
; CHECK: e5 f0 f6 d0 00 74 09 f5 f0 c0 00 e5 81 24 ff f8
; CHECK: e5 f0 f6 d0 00 c0 00 e5 81 24 ff f8 e6 d0 00 f5
; CHECK: f0 e5 81 24 fe f5 81 e5 f0 22
