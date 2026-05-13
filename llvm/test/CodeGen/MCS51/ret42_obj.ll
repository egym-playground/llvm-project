; Verify binary encoding of ret i8 42:
;   MOV A, #42  = 0x74 0x2A
;   RET         = 0x22
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s -o %t
; RUN: od -A x -t x1z %t | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i8 @ret42() {
entry:
  ret i8 42
}

; Both opcodes are emitted consecutively in the .text section.
; od output for the object file places them on the same 16-byte row:
;   000030 05 00 01 00 74 2a 22 00 ...
; A single pattern covering all three bytes is sufficient and unambiguous.
; CHECK: 74 2a 22
