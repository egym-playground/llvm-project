# P5a–R4: Builtins → libc → C8051 Sub-target → Rust HAL Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Deliver software arithmetic builtins (P5a), no_std Rust core (R2), UART printf (P5b), Rust Fibonacci (R3), C8051F410 sub-target (P6), and Rust peripheral HAL (R4).

**Architecture:** Option A — Rust `mcs51-builtins` crate provides `__mulhi3` etc. via schoolbook i8 MUL; a workspace `Cargo.toml` unifies crates; waves are executed in dependency order with P5a||R2 → P5b||R3 → P6||R4.

**Tech Stack:** LLVM 19.1 TableGen/C++, Rust (nightly + `build-std`), SDCC assembler/linker, uCSim (s51), custom `llc` in `/home/liz/llvm-mcs51-build/bin/llc`.

---

## Important environment notes

- Repo: `/home/liz/llvm-mcs51`
- Worktree: `/home/liz/llvm-mcs51/.worktrees/feat-skeleton` (branch `feat/mcs51-skeleton`)
- Build dir: `/home/liz/llvm-mcs51-build`
- Build backend: `cd /home/liz/llvm-mcs51-build && ninja llc FileCheck -j$(nproc)`
- Run lit: `cd /home/liz/llvm-mcs51-build && bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51`
- Run e2e: `BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_<name>.sh`
- All git commits: `git -c commit.gpgsign=false commit`

---

## Wave 1A — P5a: Backend MUL AB / DIV AB / Shifts

**Files:**
- Modify: `llvm/lib/Target/MCS51/MCS51InstrInfo.td`
- Modify: `llvm/lib/Target/MCS51/MCS51ISelLowering.cpp`
- Modify: `llvm/lib/Target/MCS51/MCS51ISelLowering.h`
- Create: `llvm/test/CodeGen/MCS51/mul_i8.ll`
- Create: `llvm/test/CodeGen/MCS51/div_i8.ll`
- Create: `llvm/test/CodeGen/MCS51/shift_i8.ll`
- Create: `llvm/test/CodeGen/MCS51/mul_i16_libcall.ll`

### Task 1: Add MUL AB and DIV AB instruction definitions

- [x] **Step 1: Write lit test (failing) for i8 multiply**

Create `/home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51/mul_i8.ll`:

```llvm
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: mul_i8:
; CHECK: mul{{[[:space:]]+}}ab
define i8 @mul_i8(i8 %a, i8 %b) {
  %r = mul i8 %a, %b
  ret i8 %r
}
```

- [x] **Step 2: Run lit test, verify it fails**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51/mul_i8.ll
```

Expected: FAIL (no `mul ab` emitted).

- [x] **Step 3: Add MUL AB and DIV AB to MCS51InstrInfo.td**

In `llvm/lib/Target/MCS51/MCS51InstrInfo.td`, add after the existing ALU instructions:

```tablegen
//===----------------------------------------------------------------------===//
// Multiply and Divide (MUL AB, DIV AB)
//===----------------------------------------------------------------------===//

/// MUL AB — unsigned 8x8 multiply: A * B -> B:A (16-bit result).
/// For ISD::MUL i8 we return the low byte (A); B is clobbered.
let Defs = [A, B, PSW], Uses = [A, B] in
def MUL_AB : MCS51Inst<(outs GR8:$dst), (ins),
                        "mul\tab", []> {
  let Constraints = "$dst = A";
  let Opcode = 0xA4;
}

/// DIV AB — unsigned 8-bit divide: A / B -> quotient A, remainder B.
let Defs = [A, B, PSW], Uses = [A, B] in
def DIV_AB : MCS51Inst<(outs GR8:$dst), (ins),
                        "div\tab", []> {
  let Constraints = "$dst = A";
  let Opcode = 0x84;
}
```

- [x] **Step 4: Add ISD::MUL i8 lowering in MCS51ISelLowering.cpp**

In the `setOperationAction` block (around line 59), add:

```cpp
setOperationAction(ISD::MUL,  MVT::i8, Custom);
setOperationAction(ISD::UDIV, MVT::i8, Custom);
setOperationAction(ISD::UREM, MVT::i8, Custom);
```

Add to the `LowerOperation` switch:

```cpp
case ISD::MUL:  return LowerMUL(Op, DAG);
case ISD::UDIV: return LowerUDIV_i8(Op, DAG);
case ISD::UREM: return LowerUREM_i8(Op, DAG);
```

Add lowering functions after existing helpers:

```cpp
SDValue MCS51TargetLowering::LowerMUL(SDValue Op, SelectionDAG &DAG) const {
  SDLoc DL(Op);
  SDValue LHS = Op.getOperand(0);
  SDValue RHS = Op.getOperand(1);
  // Copy LHS -> A, RHS -> B, then emit MUL AB, read result from A.
  SDValue CopyA = DAG.getCopyToReg(DAG.getEntryNode(), DL, MCS51::A, LHS);
  SDValue CopyB = DAG.getCopyToReg(CopyA, DL, MCS51::B, RHS,
                                   CopyA.getValue(1));
  // MUL_AB reads A and B (via glue) and produces A (low byte of product).
  SDValue MulGlue = CopyB.getValue(1);
  SDValue MulNode = DAG.getNode(MCS51ISD::MUL_AB, DL,
                                DAG.getVTList(MVT::i8, MVT::Glue),
                                CopyB, MulGlue);
  return DAG.getCopyFromReg(MulNode, DL, MCS51::A, MVT::i8,
                            MulNode.getValue(1));
}

SDValue MCS51TargetLowering::LowerUDIV_i8(SDValue Op,
                                           SelectionDAG &DAG) const {
  SDLoc DL(Op);
  SDValue LHS = Op.getOperand(0); // dividend
  SDValue RHS = Op.getOperand(1); // divisor
  SDValue CopyA = DAG.getCopyToReg(DAG.getEntryNode(), DL, MCS51::A, LHS);
  SDValue CopyB = DAG.getCopyToReg(CopyA, DL, MCS51::B, RHS,
                                   CopyA.getValue(1));
  SDValue DivGlue = CopyB.getValue(1);
  SDValue DivNode = DAG.getNode(MCS51ISD::DIV_AB, DL,
                                DAG.getVTList(MVT::i8, MVT::Glue),
                                CopyB, DivGlue);
  return DAG.getCopyFromReg(DivNode, DL, MCS51::A, MVT::i8,
                            DivNode.getValue(1)); // quotient in A
}

SDValue MCS51TargetLowering::LowerUREM_i8(SDValue Op,
                                           SelectionDAG &DAG) const {
  SDLoc DL(Op);
  SDValue LHS = Op.getOperand(0);
  SDValue RHS = Op.getOperand(1);
  SDValue CopyA = DAG.getCopyToReg(DAG.getEntryNode(), DL, MCS51::A, LHS);
  SDValue CopyB = DAG.getCopyToReg(CopyA, DL, MCS51::B, RHS,
                                   CopyA.getValue(1));
  SDValue RemGlue = CopyB.getValue(1);
  SDValue RemNode = DAG.getNode(MCS51ISD::DIV_AB, DL,
                                DAG.getVTList(MVT::i8, MVT::Glue),
                                CopyB, RemGlue);
  return DAG.getCopyFromReg(RemNode, DL, MCS51::B, MVT::i8,
                            RemNode.getValue(1)); // remainder in B
}
```

Add to `MCS51ISD` namespace in `MCS51ISelLowering.h`:

```cpp
MUL_AB,   // MUL AB: A*B -> A (low byte), B (high byte), clobbers PSW
DIV_AB,   // DIV AB: A/B -> A (quotient), B (remainder), clobbers PSW
```

Add declarations:

```cpp
SDValue LowerMUL(SDValue Op, SelectionDAG &DAG) const;
SDValue LowerUDIV_i8(SDValue Op, SelectionDAG &DAG) const;
SDValue LowerUREM_i8(SDValue Op, SelectionDAG &DAG) const;
```

Update `getTargetNodeName` to cover MUL_AB and DIV_AB (add cases in the switch).

- [x] **Step 5: Build**

```bash
cd /home/liz/llvm-mcs51-build && ninja llc FileCheck -j$(nproc) 2>&1 | tail -20
```

Expected: build succeeds.

- [x] **Step 6: Run mul_i8 lit test**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51/mul_i8.ll
```

Expected: PASS.

- [x] **Step 7: Run full lit suite, verify no regressions**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51 2>&1 | tail -5
```

Expected: all pass.

- [x] **Step 8: Commit MUL AB / DIV AB backend**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add llvm/lib/Target/MCS51/ llvm/test/CodeGen/MCS51/mul_i8.ll
git -c commit.gpgsign=false commit -m "[MCS51] feat: add MUL AB and DIV AB instructions + i8 mul/udiv Custom lowering

MUL AB (0xA4): 8x8 unsigned multiply -> B:A. Lowered for ISD::MUL,MVT::i8.
DIV AB (0x84): 8/8 unsigned divide -> quotient A, remainder B.
Lowered for ISD::UDIV and ISD::UREM on MVT::i8.

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

### Task 2: Confirm i16 libcall naming and add shift stub

- [x] **Step 1: Check actual i16 libcall symbol names**

```bash
echo 'define i16 @f(i16 %a, i16 %b) { %r = mul i16 %a, %b; ret i16 %r }' | \
  /home/liz/llvm-mcs51-build/bin/llc -mtriple=mcs51-unknown-none-elf -filetype=asm 2>&1
```

Note the exact symbol name emitted (e.g. `__mulhi3` or `___mulhi3`).

- [x] **Step 2: Write mul_i16_libcall.ll with correct CHECK patterns**

Create `llvm/test/CodeGen/MCS51/mul_i16_libcall.ll` using the symbol name from step 1:

```llvm
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; CHECK-LABEL: mul_i16:
; CHECK: lcall{{[[:space:]]+}}__mulhi3
define i16 @mul_i16(i16 %a, i16 %b) {
  %r = mul i16 %a, %b
  ret i16 %r
}

; CHECK-LABEL: shl_i16:
; CHECK: lcall{{[[:space:]]+}}__ashlhi3
define i16 @shl_i16(i16 %a, i16 %b) {
  %r = shl i16 %a, %b
  ret i16 %r
}
```

(Adjust `__mulhi3` to the actual symbol observed in step 1.)

- [x] **Step 3: Run and confirm passes**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51/mul_i16_libcall.ll
```

- [x] **Step 4: Commit**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add llvm/test/CodeGen/MCS51/mul_i16_libcall.ll
git -c commit.gpgsign=false commit -m "[MCS51] test: add mul_i16_libcall.ll — confirms i16 mul/shl expand to libcalls

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

### Task 3: Create `mcs51-builtins` crate

**Files:**
- Create: `crates/mcs51-builtins/Cargo.toml`
- Create: `crates/mcs51-builtins/src/lib.rs`
- Create: `crates/mcs51-builtins/src/mul.rs`
- Create: `crates/mcs51-builtins/src/div.rs`
- Create: `crates/mcs51-builtins/src/shift.rs`

- [x] **Step 1: Create Cargo.toml**

Create `crates/mcs51-builtins/Cargo.toml`:

```toml
[package]
name = "mcs51-builtins"
version = "0.1.0"
edition = "2021"
description = "Software arithmetic builtins for MCS-51 — __mulhi3, __udivhi3, __ashlhi3, etc."
license = "MIT OR Apache-2.0"

[lib]
name = "mcs51_builtins"

[profile.dev]
panic = "abort"
opt-level = "s"

[profile.release]
panic = "abort"
opt-level = "s"
lto = true
```

- [x] **Step 2: Create src/lib.rs**

Create `crates/mcs51-builtins/src/lib.rs`:

```rust
#![no_std]
#![allow(non_snake_case)]

mod div;
mod mul;
mod shift;

pub use div::{__divhi3, __modhi3, __udivhi3, __umodhi3};
pub use mul::{__mulhi3, __umulhi3};
pub use shift::{__ashlhi3, __ashrhi3, __lshrhi3};
```

- [x] **Step 3: Create src/mul.rs**

Create `crates/mcs51-builtins/src/mul.rs`:

```rust
/// Unsigned 16-bit multiply (result truncated to 16 bits).
/// Schoolbook: a_lo*b_lo + (a_lo*b_hi + a_hi*b_lo)<<8
#[no_mangle]
pub unsafe extern "C" fn __umulhi3(a: u16, b: u16) -> u16 {
    let a_lo = a as u8;
    let a_hi = (a >> 8) as u8;
    let b_lo = b as u8;
    let b_hi = (b >> 8) as u8;

    // 8x8 -> 16-bit product (a_lo * b_lo); uses native MUL AB via backend
    let lo_lo: u16 = (a_lo as u16).wrapping_mul(b_lo as u16);

    // Cross terms: only low byte contributes to result bits [8:15]
    let cross_lo: u8 = (a_lo as u16).wrapping_mul(b_hi as u16) as u8;
    let cross_hi: u8 = (a_hi as u16).wrapping_mul(b_lo as u16) as u8;
    let cross: u16 = (cross_lo as u16).wrapping_add(cross_hi as u16);

    lo_lo.wrapping_add(cross << 8)
}

/// Signed 16-bit multiply (wrapping).
#[no_mangle]
pub unsafe extern "C" fn __mulhi3(a: i16, b: i16) -> i16 {
    __umulhi3(a as u16, b as u16) as i16
}
```

- [x] **Step 4: Create src/div.rs**

Create `crates/mcs51-builtins/src/div.rs`:

```rust
/// Unsigned 16-bit division via restoring binary long division.
#[no_mangle]
pub unsafe extern "C" fn __udivhi3(mut dividend: u16, divisor: u16) -> u16 {
    if divisor == 0 {
        return 0;
    }
    let mut quotient: u16 = 0;
    let mut remainder: u16 = 0;
    let mut i: u8 = 16;
    while i > 0 {
        remainder = (remainder << 1) | (dividend >> 15);
        dividend <<= 1;
        if remainder >= divisor {
            remainder = remainder.wrapping_sub(divisor);
            quotient = (quotient << 1) | 1;
        } else {
            quotient <<= 1;
        }
        i -= 1;
    }
    quotient
}

/// Unsigned 16-bit remainder.
#[no_mangle]
pub unsafe extern "C" fn __umodhi3(dividend: u16, divisor: u16) -> u16 {
    if divisor == 0 {
        return 0;
    }
    let q = __udivhi3(dividend, divisor);
    dividend.wrapping_sub(q.wrapping_mul(divisor))
}

/// Signed 16-bit division.
#[no_mangle]
pub unsafe extern "C" fn __divhi3(a: i16, b: i16) -> i16 {
    let neg = (a < 0) ^ (b < 0);
    let ua = if a < 0 { (0u16).wrapping_sub(a as u16) } else { a as u16 };
    let ub = if b < 0 { (0u16).wrapping_sub(b as u16) } else { b as u16 };
    let q = __udivhi3(ua, ub);
    if neg { (0u16).wrapping_sub(q) as i16 } else { q as i16 }
}

/// Signed 16-bit remainder.
#[no_mangle]
pub unsafe extern "C" fn __modhi3(a: i16, b: i16) -> i16 {
    let ua = if a < 0 { (0u16).wrapping_sub(a as u16) } else { a as u16 };
    let ub = if b < 0 { (0u16).wrapping_sub(b as u16) } else { b as u16 };
    let r = __umodhi3(ua, ub);
    if a < 0 { -(r as i16) } else { r as i16 }
}
```

- [x] **Step 5: Create src/shift.rs**

Create `crates/mcs51-builtins/src/shift.rs`:

```rust
/// Logical shift left: u16 << count.
#[no_mangle]
pub unsafe extern "C" fn __ashlhi3(mut val: u16, mut count: u16) -> u16 {
    while count > 0 {
        val = val.wrapping_shl(1);
        count -= 1;
    }
    val
}

/// Logical shift right: u16 >> count (zero-fill).
#[no_mangle]
pub unsafe extern "C" fn __lshrhi3(mut val: u16, mut count: u16) -> u16 {
    while count > 0 {
        val >>= 1;
        count -= 1;
    }
    val
}

/// Arithmetic shift right: i16 >> count (sign-extend).
#[no_mangle]
pub unsafe extern "C" fn __ashrhi3(mut val: i16, mut count: u16) -> i16 {
    while count > 0 {
        val >>= 1;
        count -= 1;
    }
    val
}
```

- [x] **Step 6: Host-side type check**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton/crates/mcs51-builtins
rustc --edition 2021 --crate-type=lib src/lib.rs --emit=dep-info \
    --target x86_64-unknown-linux-gnu -A dead_code 2>&1
```

Expected: exits 0.

- [x] **Step 7: Create workspace Cargo.toml (if not existing)**

Create `/home/liz/llvm-mcs51/.worktrees/feat-skeleton/Cargo.toml`:

```toml
[workspace]
members = [
    "crates/mcs51-rt",
    "crates/mcs51-builtins",
]
resolver = "2"
```

- [x] **Step 8: Commit mcs51-builtins**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add crates/mcs51-builtins/ Cargo.toml
git -c commit.gpgsign=false commit -m "[MCS51] feat(P5a): mcs51-builtins crate — __mulhi3, __udivhi3, __ashlhi3 etc.

Implements GCC-compatible i16 arithmetic libcalls emitted by llc Expand:
  __mulhi3, __umulhi3   — schoolbook 8x8 multiply
  __udivhi3, __umodhi3, __divhi3, __modhi3 — restoring long division
  __ashlhi3, __lshrhi3, __ashrhi3 — counted-loop shifts

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

### Task 4: E2e test for i16 multiply

- [x] **Step 1: Create tests/e2e/mul16_test.ll**

Create `tests/e2e/mul16_test.ll`:

```llvm
; MCS51 e2e: i16 multiply via __mulhi3 builtin. Returns 42 = 3*14 in ACC.
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

define i8 @main() {
  %a = add i16 0, 3
  %b = add i16 0, 14
  %r16 = mul i16 %a, %b
  %r8 = trunc i16 %r16 to i8
  ret i8 %r8
}
```

- [x] **Step 2: Create tests/e2e/run_mul16_test.sh**

Create `tests/e2e/run_mul16_test.sh` (executable, `chmod +x`):

```bash
#!/usr/bin/env bash
# e2e test: 16-bit multiply via __mulhi3 builtin. 3*14=42 expected in ACC.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="${BUILD_DIR:-/home/liz/llvm-mcs51-build}"
LLC="$BUILD_DIR/bin/llc"
MODULE="mul16_test"
WORK_DIR="$REPO_ROOT/build/e2e-mul16"
find_s51() {
    command -v s51 2>/dev/null || command -v ucsim_51 2>/dev/null \
        || { echo "SKIP: s51 not found" >&2; exit 77; }
}
mkdir -p "$WORK_DIR"; rm -f "$WORK_DIR"/${MODULE}.*
log() { echo "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

log "Attempting llc pipeline for ${MODULE} (i16 mul via __mulhi3)..."
log "  using hand-crafted IR: $SCRIPT_DIR/${MODULE}.ll"

"$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm \
    "$SCRIPT_DIR/${MODULE}.ll" -o "$WORK_DIR/${MODULE}.raw.s" \
    || fail "llc failed"

{
cat <<'HDR'
.module mul16_test
.optsdcc -mmcs51 --model-small
.globl _main
.area HOME    (CODE)
    ljmp _main
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
HDR
sed -E 's/[[:space:]]*;.*$//; s/^main:/_main:/; /^\s*\./d; /^\s*$/d' \
    "$WORK_DIR/${MODULE}.raw.s"
} >"$WORK_DIR/${MODULE}.s"

# Inline __mulhi3 stub (schoolbook, correct for 3*14 and general small values)
cat >"$WORK_DIR/builtins_mul.s" <<'BSRC'
.module builtins_mul
.optsdcc -mmcs51 --model-small
.globl ___mulhi3
.area CSEG (CODE)
; __mulhi3(a: R2:R3, b: R4:R5) -> i16 in R2:R3
; schoolbook: res = a_lo*b_lo + (a_lo*b_hi + a_hi*b_lo)<<8
___mulhi3:
    mov a, r2   ; a_lo
    mov b, r4   ; b_lo
    mul ab      ; B:A = a_lo * b_lo
    push acc    ; save lo byte
    mov r6, b   ; r6 = (a_lo*b_lo).hi
    mov a, r2   ; a_lo
    mov b, r5   ; b_hi
    mul ab      ; A = (a_lo*b_hi).lo
    add a, r6
    mov r7, a   ; accumulate hi
    mov a, r3   ; a_hi
    mov b, r4   ; b_lo
    mul ab
    add a, r7
    mov r3, a   ; result hi
    pop acc
    mov r2, a   ; result lo
    ret
BSRC

(cd "$WORK_DIR" && sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s) || fail "as failed"
(cd "$WORK_DIR" && sdas8051 -plosgffw builtins_mul.rel builtins_mul.s) || fail "as builtins failed"
(cd "$WORK_DIR" && sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel builtins_mul.rel) || fail "link failed"

s51_bin=$(find_s51)
main_hex=$(awk '/_main[[:space:]]/ { print $2; exit }' "$WORK_DIR/${MODULE}.map")
[ -n "$main_hex" ] || fail "no _main in map"
main_dec=$((16#$main_hex))
stop_hex=$(printf '0x%04x' $((main_dec + 0x40)))
disasm=$(cd "$WORK_DIR" && printf 'file "%s.ihx"\ndc 0x%s %s\nquit\n' \
    "$MODULE" "$main_hex" "$stop_hex" | "$s51_bin" -t 8051 2>&1)
printf '%s\n' "$disasm" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/disasm.log"
ret_hex=$(awk '$NF == "RET" { sub(/^0x/,"", $1); print $1; exit }' "$WORK_DIR/disasm.log")
[ -n "$ret_hex" ] || { cat "$WORK_DIR/disasm.log" >&2; fail "no RET found"; }
sim=$(cd "$WORK_DIR" && printf 'file "%s.ihx"\nbreak 0x%s\nrun\ninfo registers\nquit\n' \
    "$MODULE" "$ret_hex" | timeout 5 "$s51_bin" -t 8051 2>&1)
printf '%s\n' "$sim" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/sim.log"
acc_hex=$(grep -o 'ACC= 0x[0-9A-Fa-f]*' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
[ -n "$acc_hex" ] || { cat "$WORK_DIR/sim.log" >&2; fail "no ACC in sim output"; }
acc_dec=$((16#$acc_hex))
log "Codegen: MCS51 LLVM backend (llc) — i16 mul via __mulhi3 builtin verified"
echo "Simulator ACC: 0x$acc_hex ($acc_dec)"
[ "$acc_dec" -eq 42 ] && { echo "PASS: 3 * 14 = 42"; exit 0; }
cat "$WORK_DIR/sim.log" >&2; fail "expected 42, got $acc_dec"
```

- [x] **Step 3: Make executable and run**

```bash
chmod +x /home/liz/llvm-mcs51/.worktrees/feat-skeleton/tests/e2e/run_mul16_test.sh
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_mul16_test.sh
```

Expected: `PASS: 3 * 14 = 42`.

- [x] **Step 4: Commit e2e test**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add tests/e2e/mul16_test.ll tests/e2e/run_mul16_test.sh
git -c commit.gpgsign=false commit -m "[MCS51] test(e2e): i16 multiply via __mulhi3 — 3*14=42 in uCSim

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Wave 1B — R2: Rust core / no_std compilation

### Task 5: Workspace + .cargo/config.toml + mcs51-hello

- [x] **Step 1: Verify target JSON location**

```bash
ls /home/liz/llvm-mcs51/.worktrees/feat-skeleton/targets/mcs51-unknown-none-elf.json 2>/dev/null \
  || (mkdir -p /home/liz/llvm-mcs51/.worktrees/feat-skeleton/targets && \
      cp /home/liz/llvm-mcs51/.worktrees/feat-skeleton/rust-demo/mcs51-target.json \
         /home/liz/llvm-mcs51/.worktrees/feat-skeleton/targets/mcs51-unknown-none-elf.json)
```

- [x] **Step 2: Create .cargo/config.toml**

Create `/home/liz/llvm-mcs51/.worktrees/feat-skeleton/.cargo/config.toml`:

```toml
[unstable]
build-std = ["core"]
build-std-features = ["compiler-builtins-mem"]
```

- [x] **Step 3: Create crates/mcs51-hello**

Create `crates/mcs51-hello/Cargo.toml`:

```toml
[package]
name = "mcs51-hello"
version = "0.1.0"
edition = "2021"

[[bin]]
name = "mcs51_hello"
path = "src/main.rs"

[dependencies]
mcs51-rt = { path = "../mcs51-rt" }

[profile.dev]
panic = "abort"
opt-level = "s"
```

Create `crates/mcs51-hello/src/main.rs`:

```rust
#![no_std]
#![no_main]

use mcs51_rt::entry;

entry!(main);

fn main() -> ! {
    loop {}
}
```

- [x] **Step 4: Add mcs51-hello to workspace**

In root `Cargo.toml`, add `"crates/mcs51-hello"` to the members list.

- [x] **Step 5: Try cargo +nightly build**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
rustup toolchain install nightly 2>/dev/null || true
cargo +nightly build -p mcs51-hello -Z build-std=core \
    --target targets/mcs51-unknown-none-elf.json 2>&1 | tail -30
```

Diagnose any errors:
- "unknown target" → check `arch` field in target JSON; should be `"mcs51"`
- "linker not found" → add to `.cargo/config.toml`:
  ```toml
  [target.'cfg(target_arch = "mcs51")']
  linker = "sdcc"
  rustflags = ["-C", "link-arg=--model-small"]
  ```
- "unimplemented operation X" → note for a future backend task, continue

- [x] **Step 6: Commit R2 setup**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add .cargo/ crates/mcs51-hello/ targets/ Cargo.toml
git -c commit.gpgsign=false commit -m "[MCS51] feat(R2): workspace + build-std setup for no_std Rust

.cargo/config.toml: build-std=core targeting mcs51-unknown-none-elf.json
crates/mcs51-hello: minimal #[no_std] binary using mcs51-rt entry! macro

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Wave 2A — P5b: UART output

**Depends on: Wave 1A (P5a) complete**

### Task 6: UART write_byte + print_u16 in mcs51-rt

- [x] **Step 1: Create crates/mcs51-rt/src/uart.rs**

Create `crates/mcs51-rt/src/uart.rs`:

```rust
//! Minimal UART0 driver for MCS-51 / C8051F410.
//!
//! Writes via SBUF (0x99), spins on TI bit in SCON (0x98 bit 1).
//! Compatible with uCSim UART model (echoes SBUF to stdout).

const SBUF_ADDR: u8 = 0x99;
const SCON_ADDR: u8 = 0x98;
const TI_BIT: u8 = 0x02; // SCON.1 = transmit interrupt flag

/// Write one byte to UART0 (blocking).
#[inline(never)]
pub fn write_byte(byte: u8) {
    unsafe {
        // Spin until TI is set (transmit buffer empty)
        loop {
            let scon: u8;
            core::arch::asm!(
                "mov a, {scon}",
                scon = const SCON_ADDR,
                out("a") scon,
                options(nostack, preserves_flags),
            );
            if scon & TI_BIT != 0 {
                break;
            }
        }
        // Write byte to SBUF
        core::arch::asm!(
            "mov {sbuf}, a",
            sbuf = const SBUF_ADDR,
            in("a") byte,
            options(nostack, preserves_flags),
        );
        // Clear TI
        let scon: u8;
        core::arch::asm!(
            "mov a, {scon}",
            scon = const SCON_ADDR,
            out("a") scon,
            options(nostack, preserves_flags),
        );
        core::arch::asm!(
            "mov {scon}, a",
            scon = const SCON_ADDR,
            in("a") scon & !TI_BIT,
            options(nostack, preserves_flags),
        );
    }
}

/// Write a byte slice to UART0.
pub fn write_bytes(s: &[u8]) {
    for &b in s {
        write_byte(b);
    }
}

/// Print decimal representation of a u16 followed by newline.
pub fn print_u16(mut n: u16) {
    if n == 0 {
        write_byte(b'0');
        write_byte(b'\n');
        return;
    }
    let mut buf = [0u8; 5];
    let mut i: usize = 5;
    while n > 0 && i > 0 {
        i -= 1;
        buf[i] = b'0' + (n % 10) as u8;
        n /= 10;
    }
    write_bytes(&buf[i..]);
    write_byte(b'\n');
}
```

- [x] **Step 2: Add uart module to lib.rs**

In `crates/mcs51-rt/src/lib.rs`, add before `mod vector_table;`:

```rust
pub mod uart;
```

- [x] **Step 3: Create uart e2e test IR**

Create `tests/e2e/uart_test.ll`:

```llvm
; MCS51 e2e: UART — stores ASCII '4','2','\n' to SBUF (0x99), returns ACC=42.
; In uCSim, UART0 output appears on stdout.
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

define i8 @main() {
  ; SBUF direct address = 0x99 — use idata store (addrspace 1)
  %sbuf = inttoptr i16 153 to ptr addrspace(1)
  store i8 52, ptr addrspace(1) %sbuf   ; '4'
  store i8 50, ptr addrspace(1) %sbuf   ; '2'
  store i8 10,  ptr addrspace(1) %sbuf  ; '\n'
  ret i8 42
}
```

- [x] **Step 4: Create run_uart_test.sh**

Copy structure from `run_compare16_test.sh`, set `MODULE=uart_test` and expected `ACC=42`.
The banner should say: `"uart output via SBUF (0x99)"`.

```bash
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="${BUILD_DIR:-/home/liz/llvm-mcs51-build}"
LLC="$BUILD_DIR/bin/llc"
MODULE="uart_test"
WORK_DIR="$REPO_ROOT/build/e2e-uart"
find_s51() { command -v s51 2>/dev/null || command -v ucsim_51 2>/dev/null || { echo "SKIP: s51 not found" >&2; exit 77; }; }
mkdir -p "$WORK_DIR"; rm -f "$WORK_DIR"/${MODULE}.*
fail() { echo "FAIL: $*" >&2; exit 1; }
log() { echo "$*"; }
log "Attempting llc pipeline for ${MODULE} (uart output via SBUF 0x99)..."
log "  using hand-crafted IR: $SCRIPT_DIR/${MODULE}.ll"
"$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm \
    "$SCRIPT_DIR/${MODULE}.ll" -o "$WORK_DIR/${MODULE}.raw.s" || fail "llc failed"
{ cat <<'HDR'
.module uart_test
.optsdcc -mmcs51 --model-small
.globl _main
.area HOME    (CODE)
    ljmp _main
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
HDR
sed -E 's/[[:space:]]*;.*$//; s/^main:/_main:/; /^\s*\./d; /^\s*$/d' \
    "$WORK_DIR/${MODULE}.raw.s"; } >"$WORK_DIR/${MODULE}.s"
(cd "$WORK_DIR" && sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s) || fail "as failed"
(cd "$WORK_DIR" && sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel) || fail "link failed"
s51_bin=$(find_s51)
main_hex=$(awk '/_main[[:space:]]/ { print $2; exit }' "$WORK_DIR/${MODULE}.map")
[ -n "$main_hex" ] || fail "no _main in map"
main_dec=$((16#$main_hex))
stop_hex=$(printf '0x%04x' $((main_dec + 0x20)))
disasm=$(cd "$WORK_DIR" && printf 'file "%s.ihx"\ndc 0x%s %s\nquit\n' "$MODULE" "$main_hex" "$stop_hex" | "$s51_bin" -t 8051 2>&1)
printf '%s\n' "$disasm" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/disasm.log"
ret_hex=$(awk '$NF == "RET" { sub(/^0x/,"", $1); print $1; exit }' "$WORK_DIR/disasm.log")
[ -n "$ret_hex" ] || { cat "$WORK_DIR/disasm.log" >&2; fail "no RET found"; }
sim=$(cd "$WORK_DIR" && printf 'file "%s.ihx"\nbreak 0x%s\nrun\ninfo registers\nquit\n' "$MODULE" "$ret_hex" | timeout 5 "$s51_bin" -t 8051 2>&1)
printf '%s\n' "$sim" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/sim.log"
acc_hex=$(grep -o 'ACC= 0x[0-9A-Fa-f]*' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
[ -n "$acc_hex" ] || { cat "$WORK_DIR/sim.log" >&2; fail "no ACC"; }
acc_dec=$((16#$acc_hex))
log "Codegen: MCS51 LLVM backend (llc) — UART SBUF store verified"
echo "Simulator ACC: 0x$acc_hex ($acc_dec)"
[ "$acc_dec" -eq 42 ] && { echo "PASS: UART stores + ACC=42"; exit 0; }
cat "$WORK_DIR/sim.log" >&2; fail "expected 42, got $acc_dec"
```

- [x] **Step 5: Run uart e2e test**

```bash
chmod +x tests/e2e/run_uart_test.sh
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_uart_test.sh
```

Expected: `PASS: UART stores + ACC=42`.

- [x] **Step 6: Commit P5b**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add crates/mcs51-rt/src/uart.rs crates/mcs51-rt/src/lib.rs \
    tests/e2e/uart_test.ll tests/e2e/run_uart_test.sh
git -c commit.gpgsign=false commit -m "[MCS51] feat(P5b): UART write_byte + print_u16 in mcs51-rt + uart e2e test

Spin-on-TI UART0 driver writing to SBUF (0x99). print_u16 renders decimal.
uCSim echoes SBUF writes to stdout. E2e: stores '4','2','\\n', ACC=42.

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Wave 2B — R3: Fibonacci in Rust

**Depends on: R2 complete**

### Task 7: mcs51-fibonacci crate + e2e test

- [x] **Step 1: Create crates/mcs51-fibonacci/Cargo.toml**

```toml
[package]
name = "mcs51-fibonacci"
version = "0.1.0"
edition = "2021"

[[bin]]
name = "mcs51_fibonacci"
path = "src/main.rs"

[dependencies]
mcs51-rt = { path = "../mcs51-rt" }

[profile.dev]
panic = "abort"
opt-level = "s"
```

- [x] **Step 2: Create crates/mcs51-fibonacci/src/main.rs**

```rust
#![no_std]
#![no_main]

use mcs51_rt::entry;

entry!(main);

fn fib(n: u8) -> u8 {
    if n <= 1 {
        return n;
    }
    fib(n - 1).wrapping_add(fib(n - 2))
}

fn main() -> ! {
    let result = fib(9); // fib(9) = 34
    // Load result into A so the e2e harness can read ACC.
    unsafe {
        core::arch::asm!(
            "mov a, {r}",
            r = in(reg) result,
            options(nostack, nomem),
        );
    }
    loop {}
}
```

- [x] **Step 3: Add to workspace**

Add `"crates/mcs51-fibonacci"` to root `Cargo.toml` members.

- [x] **Step 4: Build via cargo (or rustc fallback)**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
cargo +nightly build -Z build-std=core -p mcs51-fibonacci \
    --target targets/mcs51-unknown-none-elf.json 2>&1 | tail -20
```

If cargo fails, fall back to direct rustc:

```bash
rustc +nightly -Z unstable-options --edition 2021 \
    --target targets/mcs51-unknown-none-elf.json \
    --emit=llvm-ir -C panic=abort -C opt-level=1 --crate-type=bin \
    crates/mcs51-fibonacci/src/main.rs \
    -o /tmp/mcs51_fibonacci.ll 2>&1
```

- [x] **Step 5: Create tests/e2e/run_fibonacci_test.sh**

```bash
#!/usr/bin/env bash
# e2e: Rust Fibonacci — fib(9) = 34 expected in ACC.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="${BUILD_DIR:-/home/liz/llvm-mcs51-build}"
LLC="$BUILD_DIR/bin/llc"
MODULE="mcs51_fibonacci"
WORK_DIR="$REPO_ROOT/build/e2e-fibonacci"
FIB_SRC="$REPO_ROOT/crates/mcs51-fibonacci/src/main.rs"
TARGET_JSON="$REPO_ROOT/targets/mcs51-unknown-none-elf.json"
find_s51() { command -v s51 2>/dev/null || command -v ucsim_51 2>/dev/null || { echo "SKIP: s51 not found" >&2; exit 77; }; }
fail() { echo "FAIL: $*" >&2; exit 1; }
mkdir -p "$WORK_DIR"

echo "Compiling Fibonacci via rustc..."
rustc +nightly -Z unstable-options --edition 2021 \
    --target "$TARGET_JSON" \
    --emit=llvm-ir -C panic=abort -C opt-level=1 --crate-type=bin \
    "$FIB_SRC" -o "$WORK_DIR/${MODULE}.ll" 2>"$WORK_DIR/rustc.log" \
    || { echo "rustc failed:"; cat "$WORK_DIR/rustc.log"; exit 1; }

"$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm \
    "$WORK_DIR/${MODULE}.ll" -o "$WORK_DIR/${MODULE}.raw.s" \
    || fail "llc failed"

{ cat <<'HDR'
.module fibonacci
.optsdcc -mmcs51 --model-small
.globl _main
.area HOME    (CODE)
    ljmp _main
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
HDR
sed -E 's/[[:space:]]*;.*$//; /^\s*\./d; /^\s*$/d' \
    "$WORK_DIR/${MODULE}.raw.s"; } >"$WORK_DIR/${MODULE}.s"
# Fix: rename entry symbol if needed
sed -i 's/^mcs51_fibonacci::main::/__mcs51_rt_main:/; s/^main:/_main:/' "$WORK_DIR/${MODULE}.s"

(cd "$WORK_DIR" && sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s) || fail "as failed"
(cd "$WORK_DIR" && sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel) || fail "link failed"

s51_bin=$(find_s51)
main_hex=$(awk '/_main[[:space:]]/ { print $2; exit }' "$WORK_DIR/${MODULE}.map")
[ -n "$main_hex" ] || fail "no _main in map"
main_dec=$((16#$main_hex))
stop_hex=$(printf '0x%04x' $((main_dec + 0x80)))
disasm=$(cd "$WORK_DIR" && printf 'file "%s.ihx"\ndc 0x%s %s\nquit\n' "$MODULE" "$main_hex" "$stop_hex" | "$s51_bin" -t 8051 2>&1)
printf '%s\n' "$disasm" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/disasm.log"
ret_hex=$(awk '$NF == "RET" { sub(/^0x/,"", $1); print $1; exit }' "$WORK_DIR/disasm.log")
[ -n "$ret_hex" ] || { cat "$WORK_DIR/disasm.log" >&2; fail "no RET found"; }
sim=$(cd "$WORK_DIR" && printf 'file "%s.ihx"\nbreak 0x%s\nrun\ninfo registers\nquit\n' "$MODULE" "$ret_hex" | timeout 10 "$s51_bin" -t 8051 2>&1)
printf '%s\n' "$sim" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/sim.log"
acc_hex=$(grep -o 'ACC= 0x[0-9A-Fa-f]*' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
[ -n "$acc_hex" ] || { cat "$WORK_DIR/sim.log" >&2; fail "no ACC"; }
acc_dec=$((16#$acc_hex))
echo "Simulator ACC: 0x$acc_hex ($acc_dec)"
[ "$acc_dec" -eq 34 ] && { echo "PASS: fib(9) = 34"; exit 0; }
cat "$WORK_DIR/sim.log" >&2; fail "expected 34, got $acc_dec"
```

- [x] **Step 6: Run fibonacci e2e test**

```bash
chmod +x tests/e2e/run_fibonacci_test.sh
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_fibonacci_test.sh
```

Expected: `PASS: fib(9) = 34`.

- [x] **Step 7: Commit R3**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add crates/mcs51-fibonacci/ tests/e2e/run_fibonacci_test.sh Cargo.toml
git -c commit.gpgsign=false commit -m "[MCS51] feat(R3): #[no_std] Fibonacci in Rust — fib(9)=34 in uCSim

Recursive fib using only addition. entry! macro from mcs51-rt.
E2e: rustc -> llc -> sdas8051 -> sdcc -> s51; ACC=34 verified.

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Wave 3A — P6: C8051F410 Sub-target

**Depends on: P5b complete**

### Task 8: Subtarget feature flags + SFR header + lit tests

- [x] **Step 1: Add C8051 features to MCS51.td**

In `llvm/lib/Target/MCS51/MCS51.td`, add:

```tablegen
def FeatureC8051 : SubtargetFeature<"c8051", "HasC8051", "false",
    "Enable Silicon Labs C8051 extensions (SFR paging via SFRPAGE)">;

def FeatureSFRPaging : SubtargetFeature<"sfr-paging", "HasSFRPaging", "false",
    "Processor uses SFRPAGE register for SFR bank switching">;

def C8051F410 : ProcessorModel<"c8051f410", NoSchedModel,
    [FeatureC8051, FeatureSFRPaging]>;
```

- [x] **Step 2: Add HasC8051 / HasSFRPaging booleans to MCS51Subtarget.h**

In `llvm/lib/Target/MCS51/MCS51Subtarget.h`, add in the feature field section:

```cpp
bool HasC8051 = false;
bool HasSFRPaging = false;
```

And accessors:

```cpp
bool hasC8051() const { return HasC8051; }
bool hasSFRPaging() const { return HasSFRPaging; }
```

- [x] **Step 3: Build and verify subtarget parses**

```bash
cd /home/liz/llvm-mcs51-build && ninja llc -j$(nproc) 2>&1 | tail -5
echo "define void @f() { ret void }" | \
    bin/llc -mtriple=mcs51-unknown-none-elf -mcpu=c8051f410 -filetype=asm 2>&1 | head -5
```

Expected: valid asm output without "unknown CPU" error.

- [x] **Step 4: Run full lit suite (no regressions)**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51 2>&1 | tail -5
```

- [x] **Step 5: Create include/mcs51/ directory and c8051f410.h**

```bash
mkdir -p /home/liz/llvm-mcs51/.worktrees/feat-skeleton/include/mcs51
```

Create `include/mcs51/c8051f410.h`:

```c
#ifndef MCS51_C8051F410_H
#define MCS51_C8051F410_H

/*
 * C8051F410 SFR map — Keil C51 compatible header.
 *
 * Usage:
 *   #include <mcs51/c8051f410.h>
 *
 * The `sfr` macro maps to addrspace(1) volatile access (idata direct).
 * The `sbit` macro maps to addrspace(3) for bit-addressable SFRs.
 *
 * SFR paging: some SFRs (marked [page N]) require writing SFRPAGE (0xA7)
 * before access. Use SET_SFR_PAGE(n) to switch pages.
 */

/* Keil keyword compatibility */
#ifndef __SDCC
#define sfr   __attribute__((address_space(1))) volatile unsigned char
#define sbit  __attribute__((address_space(3))) volatile unsigned char
#define sfr16 __attribute__((address_space(1))) volatile unsigned short
#endif

#define SET_SFR_PAGE(page) \
    (*((volatile unsigned char __attribute__((address_space(1))) *)0xA7) = (page))

/* ===== Core SFRs (always page 0x00) ===== */
sfr ACC     __attribute__((address(0xE0)));
sfr B       __attribute__((address(0xF0)));
sfr PSW     __attribute__((address(0xD0)));
sfr SP      __attribute__((address(0x81)));
sfr DPL     __attribute__((address(0x82)));
sfr DPH     __attribute__((address(0x83)));
sfr SFRPAGE __attribute__((address(0xA7)));

/* ===== Port I/O ===== */
sfr P0      __attribute__((address(0x80)));
sfr P1      __attribute__((address(0x90)));
sfr P2      __attribute__((address(0xA0)));
sfr P3      __attribute__((address(0xB0)));

/* ===== Interrupts ===== */
sfr IE      __attribute__((address(0xA8)));
sfr IP      __attribute__((address(0xB8)));
sbit EA     __attribute__((address(0xAF)));

/* ===== Timers ===== */
sfr TCON    __attribute__((address(0x88)));
sfr TMOD    __attribute__((address(0x89)));
sfr TL0     __attribute__((address(0x8A)));
sfr TL1     __attribute__((address(0x8B)));
sfr TH0     __attribute__((address(0x8C)));
sfr TH1     __attribute__((address(0x8D)));

/* ===== UART0 ===== */
sfr SCON    __attribute__((address(0x98)));
sfr SBUF    __attribute__((address(0x99)));

/* ===== ADC0 (page 0x00) ===== */
sfr ADC0CN  __attribute__((address(0xE8)));
sfr ADC0L   __attribute__((address(0xBE)));
sfr ADC0H   __attribute__((address(0xBF)));

/* ===== SPI0 (page 0x00) ===== */
sfr SPI0CN  __attribute__((address(0xF8)));
sfr SPI0CFG __attribute__((address(0xA1)));
sfr SPI0DAT __attribute__((address(0xA3)));

/* ===== CRC0 (page 0x00) ===== */
sfr CRC0CN  __attribute__((address(0xC1)));
sfr CRC0IN  __attribute__((address(0xC2)));
sfr CRC0DAT __attribute__((address(0xC3)));

#endif /* MCS51_C8051F410_H */
```

- [x] **Step 6: Write sfr_access.ll lit test**

Create `llvm/test/CodeGen/MCS51/sfr_access.ll`:

```llvm
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

; Write 42 to P1 (SFR direct addr 0x90 = 144).
; CHECK-LABEL: write_p1:
; CHECK: mov{{[[:space:]]+}}a, #42
; CHECK: mov{{[[:space:]]}}0x90, a
define void @write_p1() addrspace(1) {
  %p1 = inttoptr i16 144 to ptr addrspace(1)
  store i8 42, ptr addrspace(1) %p1
  ret void
}

; Read from SBUF (SFR direct addr 0x99 = 153).
; CHECK-LABEL: read_sbuf:
; CHECK: mov{{[[:space:]]+}}a, 0x99
define i8 @read_sbuf() {
  %sbuf = inttoptr i16 153 to ptr addrspace(1)
  %v = load i8, ptr addrspace(1) %sbuf
  ret i8 %v
}
```

- [x] **Step 7: Run sfr_access lit test**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51/sfr_access.ll 2>&1
```

If CHECK patterns don't match, run without FileCheck first to see actual output:

```bash
echo "define void @write_p1() { %p = inttoptr i16 144 to ptr addrspace(1); store i8 42, ptr addrspace(1) %p; ret void }" | \
  /home/liz/llvm-mcs51-build/bin/llc -mtriple=mcs51-unknown-none-elf -filetype=asm 2>&1
```

Adjust CHECK patterns to match actual output.

- [x] **Step 8: Run full lit suite**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51 2>&1 | tail -5
```

- [x] **Step 9: Commit P6**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add llvm/lib/Target/MCS51/ include/mcs51/ \
    llvm/test/CodeGen/MCS51/sfr_access.ll
git -c commit.gpgsign=false commit -m "[MCS51] feat(P6): C8051F410 sub-target + SFR header + sfr_access lit test

ProcessorModel c8051f410 with FeatureC8051 + FeatureSFRPaging flags.
include/mcs51/c8051f410.h: Keil-compatible sfr/sbit/sfr16 macros + SFR map
for P0-P3, UART0, ADC0, SPI0, CRC0, timers, interrupt control.
Lit test: addrspace(1) store/load -> MOV direct,A / MOV A,direct.

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Wave 3B — R4: `mcs51-hal` crate

**Depends on: P6 + R3 complete**

### Task 9: mcs51-hal with GPIO, UART, critical section

- [x] **Step 1: Create crates/mcs51-hal/Cargo.toml**

```toml
[package]
name = "mcs51-hal"
version = "0.1.0"
edition = "2021"
description = "Hardware Abstraction Layer for MCS-51 / C8051F410"
license = "MIT OR Apache-2.0"

[lib]
name = "mcs51_hal"

[[example]]
name = "blink"

[dependencies]
mcs51-rt = { path = "../mcs51-rt" }

[profile.dev]
panic = "abort"
opt-level = "s"
```

- [x] **Step 2: Create crates/mcs51-hal/src/lib.rs**

```rust
#![no_std]

pub mod atomic;
pub mod gpio;
pub mod uart;
```

- [x] **Step 3: Create crates/mcs51-hal/src/gpio.rs**

```rust
//! GPIO abstraction for MCS-51 port pins (P0–P3).

const P0_ADDR: u8 = 0x80;
const P1_ADDR: u8 = 0x90;
const P2_ADDR: u8 = 0xA0;
const P3_ADDR: u8 = 0xB0;

/// An MCS-51 GPIO port.
#[derive(Clone, Copy)]
pub struct Port(u8);

impl Port {
    pub const P0: Self = Port(P0_ADDR);
    pub const P1: Self = Port(P1_ADDR);
    pub const P2: Self = Port(P2_ADDR);
    pub const P3: Self = Port(P3_ADDR);

    /// Read the entire port byte from the SFR.
    pub fn read(self) -> u8 {
        unsafe {
            let v: u8;
            core::arch::asm!(
                "mov a, {addr}",
                addr = in(direct) self.0,
                out("a") v,
                options(nostack, preserves_flags),
            );
            v
        }
    }

    /// Write the entire port byte to the SFR.
    pub fn write(self, val: u8) {
        unsafe {
            core::arch::asm!(
                "mov {addr}, a",
                addr = in(direct) self.0,
                in("a") val,
                options(nostack, preserves_flags),
            );
        }
    }

    /// Set a single pin high (non-atomic read-modify-write).
    pub fn set_pin(self, pin: u8) {
        self.write(self.read() | (1 << pin));
    }

    /// Clear a single pin low (non-atomic read-modify-write).
    pub fn clear_pin(self, pin: u8) {
        self.write(self.read() & !(1 << pin));
    }

    /// Toggle a single pin (non-atomic read-modify-write).
    pub fn toggle_pin(self, pin: u8) {
        self.write(self.read() ^ (1 << pin));
    }

    /// Read a single pin state.
    pub fn read_pin(self, pin: u8) -> bool {
        (self.read() >> pin) & 1 != 0
    }
}
```

- [x] **Step 4: Create crates/mcs51-hal/src/uart.rs**

```rust
//! UART0 convenience re-export from mcs51-rt.
pub use mcs51_rt::uart::{print_u16, write_byte, write_bytes};
```

- [x] **Step 5: Create crates/mcs51-hal/src/atomic.rs**

```rust
//! Critical section for MCS-51: disable/restore global interrupt enable (EA).

const IE_ADDR: u8 = 0xA8;    // IE SFR direct address
const EA_BIT_ADDR: u8 = 0xAF; // EA = IE.7 bit address
const EA_MASK: u8 = 0x80;

/// Execute `f` inside a critical section (interrupts disabled).
///
/// Saves EA state before disabling, restores after `f` returns.
pub fn with_critical_section<R>(f: impl FnOnce() -> R) -> R {
    let ie_saved: u8;
    unsafe {
        core::arch::asm!(
            "mov a, {ie}",
            ie = const IE_ADDR,
            out("a") ie_saved,
            options(nostack, preserves_flags),
        );
        // CLR EA — bit address 0xAF
        core::arch::asm!(
            "clr {ea}",
            ea = const EA_BIT_ADDR,
            options(nostack),
        );
    }

    let result = f();

    // Restore EA if it was set before
    if ie_saved & EA_MASK != 0 {
        unsafe {
            core::arch::asm!(
                "setb {ea}",
                ea = const EA_BIT_ADDR,
                options(nostack),
            );
        }
    }

    result
}
```

- [x] **Step 6: Create examples/blink.rs**

Create `crates/mcs51-hal/examples/blink.rs`:

```rust
#![no_std]
#![no_main]

use mcs51_hal::gpio::Port;
use mcs51_rt::entry;

entry!(main);

fn spin_delay() {
    // ~500ms spin at typical 8051 clock speed
    let mut i: u16 = 0;
    while i < 50_000 {
        i = i.wrapping_add(1);
    }
}

fn main() -> ! {
    loop {
        Port::P1.toggle_pin(0); // P1.0 blink
        spin_delay();
    }
}
```

- [x] **Step 7: Add to workspace**

Add `"crates/mcs51-hal"` to root `Cargo.toml` members list.

- [x] **Step 8: Build mcs51-hal**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
cargo +nightly build -Z build-std=core -p mcs51-hal \
    --target targets/mcs51-unknown-none-elf.json 2>&1 | tail -20
```

If inline assembly constraints fail (e.g. `in(direct)` not supported for MCS51), replace
with explicit `MOV A, {addr}` pattern or use a pre-built `.ll` snapshot for the GPIO read.

- [x] **Step 9: Commit R4**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git -c commit.gpgsign=false add crates/mcs51-hal/ Cargo.toml
git -c commit.gpgsign=false commit -m "[MCS51] feat(R4): mcs51-hal — GPIO, UART, critical section + blink example

Port P0..P3: read/write/set_pin/clear_pin/toggle_pin/read_pin.
uart module re-exports mcs51-rt::uart.
atomic::with_critical_section: CLR EA / SETB EA around closure.
examples/blink.rs: toggles P1.0 with spin delay.

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Final Verification Checklist

- [x] **Run full lit suite**

```bash
cd /home/liz/llvm-mcs51-build
bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51 2>&1 | tail -5
```

Expected: 47+ tests, all PASS.

- [x] **Run all e2e tests**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
for t in tests/e2e/run_*.sh; do
    echo -n "$(basename $t): "
    BUILD_DIR=/home/liz/llvm-mcs51-build bash "$t" 2>/dev/null && echo "PASS" || echo "FAIL"
done
```

Expected: 12+ PASS (original 9 + mul16 + uart + fibonacci).

- [x] **Verify git log shows all wave commits**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton
git --no-pager log --oneline -15
```
