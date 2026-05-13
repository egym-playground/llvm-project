; Hand-crafted MCS51 IR for call_chain.c
; Tests: lcall instruction, single-register argument passing, chained
; return-value forwarding through ACC.
;
; add_one(x) = x + 1  (INC A)
; main: add_one(40) → 41 in ACC, move to R2, add_one(41) → 42 in ACC, RET.
;
; Verified assembly pattern:
;   add_one:  mov a, r2 / inc a / ret
;   main:     mov a, #40 / mov r2, a / lcall add_one
;             mov r2, a  / lcall add_one / ret

target triple = "mcs51-unknown-none-elf"
target datalayout = "e-m:e-p:16:8-i8:8-i32:8-i64:8-f32:8-f64:8-n8-a:8"

define i8 @add_one(i8 %x) {
  %r = add i8 %x, 1
  ret i8 %r
}

; Chain two add_one calls: 40 → 41 → 42.
; The second call result stays in ACC; main's RET leaves ACC = 42.
define i32 @main() {
  %a = call i8 @add_one(i8 40)
  %b = call i8 @add_one(i8 %a)
  %e = zext i8 %b to i32
  ret i32 %e
}
