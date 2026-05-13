; Verify PUSH_DIR object encoding on the currently exercised frame-lowering path.
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s -o - | od -An -v -tx1 | FileCheck %s
;
; The backend currently uses PUSH_DIR to save R0 around frame-index expansion,
; so this checks the emitted direct-address form with R0's direct address 0x00.
; CHECK: c0 00

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i8 @push_dir(i8 %x) {
entry:
  %local = alloca i8
  store i8 %x, ptr %local
  %val = load i8, ptr %local
  ret i8 %val
}
