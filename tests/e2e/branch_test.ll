; Hand-crafted MCS51 IR for branch_test.c
; Tests: icmp ugt → SUBB/JC/LJMP conditional-branch sequence.
;
; clamp(x): if x > 100 return 42 else return x.
; main passes 200 (0xC8 = -56 as i8); 200 > 100 → returns 42.
;
; Phase 2 comparison lowering:
;   clr c; subb a, #101   (unsigned subtract without borrow)
;   jc  → carry set means x < 101 (else branch)
;   ljmp → no carry means x >= 101 (then branch → return 42)

target triple = "mcs51-unknown-none-elf"
target datalayout = "e-m:e-p:16:8-i8:8-i32:8-i64:8-f32:8-f64:8-n8-a:8"

define i8 @clamp(i8 %x) {
entry:
  %cmp = icmp ugt i8 %x, 100
  br i1 %cmp, label %then, label %else
then:
  ret i8 42
else:
  ret i8 %x
}

; main calls clamp(200) and returns whatever clamp returns in ACC.
; 200 as a signed i8 literal is -56; the bit pattern 0xC8 is what matters.
define i32 @main() {
  %r = call i8 @clamp(i8 -56)
  %e = zext i8 %r to i32
  ret i32 %e
}
