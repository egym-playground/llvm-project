; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; ISR with a real body: alloca + load + add + store.
; Prologue must save PSW, ACC, B, R0-R7, DPL, DPH (in that order).
; Epilogue must restore them in reverse order and end with RETI, not RET.
define void @timer_isr() #0 {
  ; CHECK-LABEL: timer_isr:
  ; CHECK: push psw
  ; CHECK-NEXT: push acc
  ; CHECK-NEXT: push b
  ; CHECK-NEXT: push 0
  ; CHECK-NEXT: push 1
  ; CHECK-NEXT: push 2
  ; CHECK-NEXT: push 3
  ; CHECK-NEXT: push 4
  ; CHECK-NEXT: push 5
  ; CHECK-NEXT: push 6
  ; CHECK-NEXT: push 7
  ; CHECK-NEXT: push dpl
  ; CHECK-NEXT: push dph
  ; CHECK: pop dph
  ; CHECK-NEXT: pop dpl
  ; CHECK-NEXT: pop 7
  ; CHECK-NEXT: pop 6
  ; CHECK-NEXT: pop 5
  ; CHECK-NEXT: pop 4
  ; CHECK-NEXT: pop 3
  ; CHECK-NEXT: pop 2
  ; CHECK-NEXT: pop 1
  ; CHECK-NEXT: pop 0
  ; CHECK-NEXT: pop b
  ; CHECK-NEXT: pop acc
  ; CHECK-NEXT: pop psw
  ; CHECK-NEXT: reti
  %slot = alloca i8, align 1
  store i8 1, ptr %slot, align 1
  %val = load i8, ptr %slot, align 1
  %inc = add i8 %val, 1
  store i8 %inc, ptr %slot, align 1
  ret void
}

; Minimal ISR with no body: still needs full save/restore + RETI.
; CHECK-LABEL: empty_isr:
; CHECK: push psw
; CHECK-NEXT: push acc
; CHECK: pop acc
; CHECK-NEXT: pop psw
; CHECK-NEXT: reti
define void @empty_isr() #0 {
  ret void
}

attributes #0 = { "interrupt" }
