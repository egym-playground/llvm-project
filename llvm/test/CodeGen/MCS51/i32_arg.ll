; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

; i32 is split across R2(byte0) R3(byte1) R4(byte2) R5(byte3).
; trunc i32 → i8: low byte is in R2.
define i8 @use_i32_low(i32 %x) {
entry:
  ; CHECK-LABEL: use_i32_low:
  ; CHECK: mov	a, r2
  ; CHECK-NEXT: ret
  %lo = trunc i32 %x to i8
  ret i8 %lo
}

; Caller side: constant 0x12345678 must be split into
;   R2=0x78 R3=0x56 R4=0x34 R5=0x12 (little-endian, byte 0 first).
; The backend first spills all byte values to a software stack frame, then
; loads them back into R2-R5 before the lcall.  Check the byte constants
; appear during the store phase and the register loads appear in order.
declare void @extern_take_i32(i32)

define void @pass_i32_const() {
entry:
  ; CHECK-LABEL: pass_i32_const:
  ; Store phase: four bytes written to stack slots.
  ; CHECK: mov{{[[:space:]]+}}a, #120
  ; CHECK: mov{{[[:space:]]+}}a, #86
  ; CHECK: mov{{[[:space:]]+}}a, #52
  ; CHECK: mov{{[[:space:]]+}}a, #18
  ; Load phase: slots reloaded into R2-R5 before the call.
  ; CHECK: mov{{[[:space:]]+}}r2, a
  ; CHECK: mov{{[[:space:]]+}}r3, a
  ; CHECK: mov{{[[:space:]]+}}r4, a
  ; CHECK: mov{{[[:space:]]+}}r5, a
  ; CHECK: lcall{{[[:space:]]+}}extern_take_i32
  call void @extern_take_i32(i32 305419896)  ; 0x12345678
  ret void
}
