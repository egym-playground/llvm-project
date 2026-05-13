; Hand-crafted MCS51 IR for globals_test
; Tests: global i8 variable store (movx @dptr, a) and load (movx a, @dptr).
;
; volatile on both accesses prevents the optimizer from eliding the load,
; so the backend must emit:
;   mov a, #42
;   mov dptr, #g_val       ; load global address into DPTR
;   movx @dptr, a          ; store 42 to xdata[g_val]
;   movx a, @dptr          ; load back from xdata[g_val]
;   ret                    ; ACC = 42
;
; Expected: simulator ACC = 42 at main's RET.
;
; Phase 4 global-variable lowering:
;   @g_val address → MCS51ISD::WRAPPER → mov dptr, #g_val (16-bit immediate)
;   store i8 ptr → movx @dptr, a
;   load  i8 ptr → movx a, @dptr

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8-a:8"
target triple = "mcs51-unknown-none-elf"

@g_val = global i8 0

define i8 @globals_test() {
entry:
  store volatile i8 42, ptr @g_val
  %v = load volatile i8, ptr @g_val
  ret i8 %v
}

; main calls globals_test() and forwards its i8 return as i32.
; On MCS51, zext i8 → i32 is a no-op: ACC already holds the value.
define i32 @main() {
  %r = call i8 @globals_test()
  %e = zext i8 %r to i32
  ret i32 %e
}
