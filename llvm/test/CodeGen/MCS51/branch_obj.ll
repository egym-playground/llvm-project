; Verify binary encoding layout for branch instructions.
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s -o %t
; RUN: od -A x -t x1z %t | FileCheck %s

; The current ELF writer leaves local LJMP targets as relocations in the object,
; so this test checks the opcode/fixup-byte layout rather than final linked
; addresses. The expected byte groups are:
;   02 00 00    = ljmp <fixup placeholder>
;   ea          = mov a, r2
;   70 00       = jnz <fixup placeholder>
;   02 00 00    = ljmp <fixup placeholder>

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
target triple = "mcs51-unknown-none-elf"

define void @unconditional_br() {
 entry:
   br label %loop

 loop:
   br label %loop
 }

 define i8 @branch_eq_zero(i8 %x) {
 entry:
   %cmp = icmp eq i8 %x, 0
   br i1 %cmp, label %yes, label %no

 yes:
   ret i8 1

 no:
   ret i8 0
 }

; CHECK:      02 00 00
; CHECK-SAME: ea 70 00 02 00 00
