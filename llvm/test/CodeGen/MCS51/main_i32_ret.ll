; RUN: llc -mtriple=mcs51-unknown-none-elf -stop-after=finalize-isel -o - < %s | FileCheck %s --check-prefix=MIR
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s --check-prefix=ASM

; i32 @main() is lowered by truncating the exit code to the low byte in ACC.

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define i32 @main() {
entry:
  ret i32 42
}

; MIR-LABEL: name: main
; MIR: [[RETVAL:%[0-9]+]]:acc = MOV_A_IMM8 42
; MIR: $a = COPY [[RETVAL]]

; ASM-LABEL: main:
; ASM:       mov a, #42
; ASM-NEXT:  ret
