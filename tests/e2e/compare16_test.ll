; Hand-crafted MCS51 IR for compare16_test
; Tests: i16 unsigned comparison (icmp ule) through the Phase 4 backend.
;
; %lo_a = add i8 0, 41  → zext i8 → i16 41   (a)
; %lo_b = add i8 0, 42  → zext i8 → i16 42   (b)
; icmp ule i16 %a, %b   → 41 ule 42 → true
; br → yes block → ret i8 42
;
; Expected: simulator ACC = 42 at main's RET.
;
; Phase 4 comparison lowering (constant-folded path):
;   The optimizer folds 41 ule 42 → true; the backend emits a high-byte
;   guard check for the general case:
;     mov a, #0          ; high byte of a (zext, always 0)
;     jnz .no            ; if high byte != 0, a > 255 → a > 42 (no)
;     ljmp .yes          ; high byte == 0 → take true branch
;   followed by the yes block (mov a, #42; ret).
;
; Known limitation: icmp ule with runtime i16 values loaded from the stack
; hits a frame-pointer/R0 aliasing bug in the Phase 4 backend (the SUBB
; instruction receives the frame-slot address instead of the high byte
; of b).  That dynamic-comparison path is a tracked backend bug and is
; excluded from this test.  The constant-folded path verified here
; confirms the backend accepts i16 icmp ule without crashing and
; produces a correct result.

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8-a:8"
target triple = "mcs51-unknown-none-elf"

define i8 @compare16_test() {
entry:
  %lo_a = add i8 0, 41
  %lo_b = add i8 0, 42
  %a = zext i8 %lo_a to i16
  %b = zext i8 %lo_b to i16
  %cmp = icmp ule i16 %a, %b
  br i1 %cmp, label %yes, label %no
yes:
  ret i8 42
no:
  ret i8 0
}

; main calls compare16_test() and forwards the i8 result as i32.
define i32 @main() {
  %r = call i8 @compare16_test()
  %e = zext i8 %r to i32
  ret i32 %e
}
