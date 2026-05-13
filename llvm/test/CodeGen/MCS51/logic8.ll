; Test bitwise logic instructions: ANL / ORL / XRL in both immediate and
; register forms.  Complements the coverage in arith8.ll by fixing specific
; operand values used as regression anchors (0x0f / 0xff boundary immediates)
; and by asserting the load-into-A preamble for single-arg functions.
;
; P2-1 coverage: ANL/ORL/XRL A,#imm8 and ANL/ORL/XRL A,Rn.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

; AND with low-nibble mask — boundary immediate 0x0f.
; CHECK-LABEL: and_imm:
; CHECK:       mov a, r2
; CHECK-NEXT:  anl a, #15
; CHECK-NEXT:  ret
define i8 @and_imm(i8 %x) {
  %r = and i8 %x, 15
  ret i8 %r
}

; OR two register args — exercises the two-arg calling convention.
; CHECK-LABEL: or_reg:
; CHECK:       mov a, r2
; CHECK-NEXT:  orl a, r3
; CHECK-NEXT:  ret
define i8 @or_reg(i8 %a, i8 %b) {
  %r = or i8 %a, %b
  ret i8 %r
}

; XOR with all-ones immediate — boundary value 0xff.
; CHECK-LABEL: xor_imm:
; CHECK:       mov a, r2
; CHECK-NEXT:  xrl a, #255
; CHECK-NEXT:  ret
define i8 @xor_imm(i8 %x) {
  %r = xor i8 %x, 255
  ret i8 %r
}
