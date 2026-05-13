; Hand-crafted MCS51 IR for logic_ops.c
; Tests: ANL (anl a, #42) via the mask() helper, single-register CC.
;
; Calling convention (Phase 2): first i8 arg in R2, return value in ACC.
; main passes 0xFF (-1 as i8) to mask; mask returns 0xFF & 42 = 42 in ACC;
; main then executes RET with ACC = 42.

target triple = "mcs51-unknown-none-elf"
target datalayout = "e-m:e-p:16:8-i8:8-i32:8-i64:8-f32:8-f64:8-n8-a:8"

define i8 @mask(i8 %x) {
  %r = and i8 %x, 42
  ret i8 %r
}

; main calls mask(0xFF) and returns the i8 result, keeping it in ACC.
; The zext to i32 is lowered as a no-op on MCS51 (ACC already holds value).
define i32 @main() {
  %r = call i8 @mask(i8 -1)
  %e = zext i8 %r to i32
  ret i32 %e
}
