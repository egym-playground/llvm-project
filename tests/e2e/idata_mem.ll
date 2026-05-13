; Hand-crafted MCS51 IR for idata_mem.c
; Tests: alloca-based stack frame — SP allocation, @R0 indirect stores,
; and B-register (SFR 0xF0) scratch usage for return value preservation.
;
; x = 21, y = 21 allocated on idata stack; x + y = 42 returned via ACC.
;
; Observed Phase 2 codegen pattern (llc constant-folds 21+21=42 but still
; exercises the full frame-allocation/deallocation sequence):
;   mov a, 129 / add a, #2 / mov 129, a   ; SP += 2 (allocate frame)
;   ... indirect stores via @R0 ...
;   mov a, #42 / mov 240, a               ; B = 42 (constant folded result)
;   mov a, 129 / add a, #254 / mov 129, a ; SP -= 2 (deallocate frame)
;   mov a, 240 / ret                       ; ACC = B = 42
;
; The B register (direct address 240 = 0xF0) is used as a callee-save
; scratch to hold the return value across the SP-restore sequence.

target triple = "mcs51-unknown-none-elf"
target datalayout = "e-m:e-p:16:8-i8:8-i32:8-i64:8-f32:8-f64:8-n8-a:8"

define i32 @main() {
  %x = alloca i8, align 1
  %y = alloca i8, align 1
  store i8 21, ptr %x, align 1
  store i8 21, ptr %y, align 1
  %vx = load i8, ptr %x, align 1
  %vy = load i8, ptr %y, align 1
  %sum = add i8 %vx, %vy
  %e   = zext i8 %sum to i32
  ret i32 %e
}
