; Regression: SETULE with k=0xFFFF must emit an unconditional branch (always-true),
; not a SUBB sequence.  Previously (before the SETUGT/SETULE normalization in
; LowerBR_CC), this path could crash or produce wrong code.
;
; ULE(x, 0xFFFF) is always true for any i16 x (unsigned 16-bit max).
; The backend special-cases K == 0xFFFF and emits an unconditional ljmp to
; the taken block without generating any compare instruction.
;
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: branch16_ule_ffff:
; No CLR C, SUBB, JC/JNC — only an unconditional jump to %taken.
; CHECK-NOT: clr{{[[:space:]]+}}c
; CHECK-NOT: subb
; CHECK: ljmp [[TAKEN:\.LBB[0-9]+_[0-9]+]]
; CHECK: [[TAKEN]]: ; %taken

define i16 @branch16_ule_ffff(i16 %x) {
entry:
  %cmp = icmp ule i16 %x, 65535
  br i1 %cmp, label %taken, label %nottaken

taken:
  ret i16 1

nottaken:
  ret i16 0
}
