; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; All four unsigned 16-bit conditions: ULT, UGE, UGT, ULE.
; Each uses a carry-chain subtract: CLR C / SUBB lo / SUBB hi / branch on carry.
;
; ULT  k   → SETULT(x, k)   → jc  (branch taken when x <  k)
; UGE  k   → SETULT layout  → jc  (branch nottaken when x < k, fall-through ≥ k)
; UGT  k   → DAGCombiner normalises to SETULT(x, k+1) → jc nottaken (x < k+1 = NOT UGT)
; ULE  k   → SETUGT(x, k) from inversion → SETUGE(x, k+1) → jnc nottaken (x ≥ k+1 = NOT ULE)
;
; k=0xFFFF boundary cases (no subtract emitted):
; ULE 0xFFFF → always-true  → unconditional ljmp taken
; UGT 0xFFFF → always-false → unconditional ljmp nottaken

; CHECK-LABEL: branch16_const:
; CHECK: clr{{[[:space:]]+}}c
; CHECK: subb{{[[:space:]]+}}a, #42
; CHECK: subb{{[[:space:]]+}}a, #0
; CHECK: jc

define i16 @branch16_const(i16 %x) {
entry:
  %cmp = icmp ult i16 %x, 42
  br i1 %cmp, label %done, label %ge

ge:
  br label %done

done:
  %r = phi i16 [ %x, %entry ], [ 42, %ge ]
  ret i16 %r
}

; CHECK-LABEL: branch16_uge_const:
; CHECK: clr{{[[:space:]]+}}c
; CHECK: subb{{[[:space:]]+}}a, #42
; CHECK: subb{{[[:space:]]+}}a, #0
; CHECK: jc

define i16 @branch16_uge_const(i16 %x) {
entry:
  %cmp = icmp uge i16 %x, 42
  br i1 %cmp, label %ge, label %lt

ge:
  ret i16 %x

lt:
  ret i16 42
}

; UGT: x > 42  →  DAGCombiner emits BR_CC(SETULT, x, 43, nottaken)
;   → subtract 43, jc to nottaken when x < 43 (= NOT UGT); fall-through = taken
; CHECK-LABEL: branch16_ugt_const:
; CHECK: clr{{[[:space:]]+}}c
; CHECK: subb{{[[:space:]]+}}a, #43
; CHECK: subb{{[[:space:]]+}}a, #0
; CHECK: jc [[UGT_NOTTAKEN:\.LBB[0-9]+_[0-9]+]]
; CHECK: [[UGT_NOTTAKEN]]: ; %nottaken

define i16 @branch16_ugt_const(i16 %x) {
entry:
  %cmp = icmp ugt i16 %x, 42
  br i1 %cmp, label %taken, label %nottaken

taken:
  ret i16 1

nottaken:
  ret i16 0
}

; ULE: x <= 42  →  DAGCombiner emits BR_CC(SETUGT, x, 42, nottaken) (inverted)
;   Backend rewrites SETUGT(x, 42) → SETUGE(x, 43): jnc branches to nottaken
;   when x >= 43 (= NOT ULE); fall-through = taken.
; CHECK-LABEL: branch16_ule_const:
; CHECK: clr{{[[:space:]]+}}c
; CHECK: subb{{[[:space:]]+}}a, #43
; CHECK: subb{{[[:space:]]+}}a, #0
; CHECK: jnc [[ULE_NOTTAKEN:\.LBB[0-9]+_[0-9]+]]
; CHECK: [[ULE_NOTTAKEN]]: ; %nottaken

define i16 @branch16_ule_const(i16 %x) {
entry:
  %cmp = icmp ule i16 %x, 42
  br i1 %cmp, label %taken, label %nottaken

taken:
  ret i16 1

nottaken:
  ret i16 0
}

; k=0xFFFF boundary: ULE(x, 0xFFFF) is always true → unconditional jump to taken.
; CHECK-LABEL: branch16_ule_always_true:
; CHECK: ljmp [[ULE_AT_TAKEN:\.LBB[0-9]+_[0-9]+]]
; CHECK: [[ULE_AT_TAKEN]]: ; %taken

define i16 @branch16_ule_always_true(i16 %x) {
entry:
  %cmp = icmp ule i16 %x, 65535
  br i1 %cmp, label %taken, label %nottaken

taken:
  ret i16 1

nottaken:
  ret i16 0
}

; k=0xFFFF boundary: UGT(x, 0xFFFF) is always false → falls through to nottaken.
; The backend drops the branch and falls through; DAGCombiner may emit a direct
; jump to nottaken.
; CHECK-LABEL: branch16_ugt_always_false:
; CHECK: ljmp [[UGT_AF_NOTTAKEN:\.LBB[0-9]+_[0-9]+]]
; CHECK: [[UGT_AF_NOTTAKEN]]: ; %nottaken

define i16 @branch16_ugt_always_false(i16 %x) {
entry:
  %cmp = icmp ugt i16 %x, 65535
  br i1 %cmp, label %taken, label %nottaken

taken:
  ret i16 1

nottaken:
  ret i16 0
}
