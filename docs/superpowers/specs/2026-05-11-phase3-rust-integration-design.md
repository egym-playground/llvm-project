# Phase 3 + Rust Integration Design

**Date:** 2026-05-11  
**Branch:** `feat/mcs51-skeleton`  
**Status:** Implemented (all success criteria met; Phase 4 extended i16 unsigned comparisons and added `insertBranch`)

---

## Context

Phase 2 delivered a working MCS51 LLVM backend with: i8 arithmetic, register moves, calling convention (R2–R7 args, A return), idata memory, branches, unsigned comparisons, stack frame, function calls, and register spill/reload. 32/32 lit tests pass; 6/6 ucsim e2e tests pass.

Phase 3 fills in the remaining backend gaps and adds a Rust-language pipeline proof-of-concept. No upstreaming — purely a prototype.

---

## Goals

1. Complete enough of the MCS51 instruction set that meaningful C programs compile
2. Prove that `#[no_std]` Rust compiles through our `llc` to working 8051 machine code running in ucsim

---

## Part A — Phase 3 Backend

Four independent streams, all parallelizable with no inter-dependencies.

### A-1: Signed Comparisons

**What:** Lower `icmp slt/sgt/sle/sge` for i8 values.

**How:** The 8051 has PSW.7 (sign/negative bit, N) and PSW.2 (overflow, OV). Signed less-than is: `(N ^ OV) == 1` after a SUBB. Concretely:
1. `CLR C`
2. `SUBB A, operand` (sets N and OV in PSW)
3. `MOV A, PSW` → read PSW byte
4. `XRL A, #0x84` → XOR N(bit7) and OV(bit2); if result has bit7 clear → N==OV → a >= b
5. Branch on bit7 via `JB ACC.7` / `JNB ACC.7`

Alternatively (simpler): use JB/JNB on PSW.7 and PSW.2 with intermediate flag. The cleaner approach is to emit a PSW-read + XRL + conditional branch sequence as a pseudo that expands post-RA.

**Verdict:** Implement as a custom lowering in `LowerBR_CC` similar to existing `ult/uge` path. Emit: `CLR_C` + `SUBB` + `MOV_A_DIR` (PSW=0xD0) + `XRL_A_IMM8` (0x84) + `JZ`/`JNZ`.

**New instructions needed:**
- `XRL_A_IMM8` (already exists — verify)
- `MOV_A_DIR` with PSW address (already exists)
- `JB_BIT` / `JNB_BIT` — optional; XRL approach avoids needing these

**Tests:** `branch_signed.ll`, `branch_signed_obj.ll`

---

### A-2: xdata Address Space

**What:** xdata (external data memory, up to 64KB) accessed via `MOVX @DPTR,A` and `MOVX A,@DPTR`. In LLVM IR, represented as address space 2 (matching SDCC convention).

**How:**
- Add `addrspace(2)` pointer recognition in `MCS51ISelLowering`
- For `load i8, ptr addrspace(2)`: lower to `MOV DPTR,#addr` + `MOVX_A_DPTR`
- For `store i8, ptr addrspace(2)`: lower to `MOV DPTR,#addr` + `MOVX_DPTR_A`
- MOVX instructions already exist in Phase 2 (DPTR work) — just need the ISD::LOAD/STORE lowering hooks for AS(2)

**New patterns:**
```
(load (addrspace 2) addr) → MOV_DPTR_IMM16 + MOVX_A_DPTR
(store val, (addrspace 2) addr) → MOV_A_RN/imm8 + MOV_DPTR_IMM16 + MOVX_DPTR_A  
```

**Tests:** `mem_xdata.ll`, `mem_xdata_obj.ll`

---

### A-3: Indirect Calls (Function Pointers)

**What:** `call i8 (i8)* %fp` — call through a function pointer.

**How:** 8051 has `JMP @A+DPTR` for computed jumps. For indirect calls, SDCC convention:
1. Load function pointer into DPTR: `MOV DPTR, #fn_ptr` (or load from memory)
2. Call via: save DPTR, emit `LCALL` to a trampoline, or use `PUSH DPH; PUSH DPL; RET` (tail-call trick)

Cleaner approach for prototype: reject multi-level indirection, support only the common case of calling a known address stored in a variable. Emit:
```
MOV DPH, <hi byte>
MOV DPL, <lo byte>  
; push return address manually, then JMP @A+DPTR with A=0
CLR A
JMP @A+DPTR
```
Or simpler still: if the function pointer value is statically resolvable, fold to LCALL. Emit a `report_fatal_error` for truly dynamic pointers initially, but handle the `ISD::BRIND` case for the common pattern.

**New instructions:** `JMP_ADPTR` (opcode 0x73), `MOV_DPH_IMM8` / `MOV_DPL_IMM8`

**Tests:** `call_indirect.ll`

---

### A-4: i16/i32 Type Legalization

**What:** Proper widening/splitting for i16 and i32 arithmetic — currently i32 arithmetic `report_fatal_error`s; i16 is partially supported via DPTR but arithmetic is missing.

**How:**
- i16 add: split into i8 pairs, use ADD (low byte) + ADDC (high byte with carry)
  - Need `ADDC_A_IMM8` / `ADDC_A_RN` (opcode 0x34/0x3n)  
- i16 sub: CLR C + SUBB (low) + SUBB (high, carry borrows correctly)
- i32: two-level split — four i8 bytes, ripple-carry ADD/SUBs
- Shift operations: LLVM will expand as long as we declare `setOperationAction(ISD::SHL, MVT::i16, Custom)` etc.

**Verdict:** Implement i16 arithmetic (ADD/SUBB pairs) + i16 load/store via idata. Mark i32 as `Expand` so LLVM splits to i16. This is significant work — target the most common cases (add, sub, compare).

**New instructions:** `ADDC_A_IMM8`, `ADDC_A_RN` (add with carry)

**Tests:** `arith16.ll`, `arith16_obj.ll`

---

## Part B — Rust Integration

### B-1: Custom Target Specification

Create `targets/mcs51-unknown-none-elf.json` — a Rust custom target JSON that points at our local `llc`.

```json
{
  "arch": "mcs51",
  "atomic-cas": false,
  "data-layout": "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8",
  "eh-frame-header": false,
  "exe-suffix": ".ihx",
  "linker-flavor": "ld.lld",
  "llvm-target": "mcs51-unknown-none-elf",
  "max-atomic-width": 8,
  "panic-strategy": "abort",
  "relocation-model": "static",
  "target-c-int-width": 16,
  "target-pointer-width": 16
}
```

> **Note on `usize`:** AVR (also 8-bit native word, 16-bit pointer) uses the same approach:
> `target-pointer-width: 16` makes `usize = u16`. This is architecturally honest —
> MCS51 DPTR is 16-bit. No faking required; same solution AVR uses.
> The data layout now includes `i64:8` and `f64:8` (matching AVR) for completeness,
> and fixes `a:8` position (alignment spec for aggregate types).
```

### B-2: Nightly Build-Std Pipeline

Using nightly Rust (already installed) with:
```bash
cargo +nightly build -Z build-std=core --target path/to/mcs51-unknown-none-elf.json
```

This compiles `libcore` from source for the MCS51 target, giving access to all of `core` (Option, Result, primitive ops, panic=abort).

The key issue: rustc's codegen calls `llc` internally with our target. Since our `llc` is a custom build in `/home/liz/llvm-mcs51-build/bin/llc`, we need to either:
- **Option B2a:** Point `LLVM_CONFIG` / `RUSTFLAGS` at our custom llc (complex)
- **Option B2b:** Use rustc `--emit=llvm-ir` then manually pipe through our `llc` (simpler for prototype)

**Decision: B2b** — emit LLVM IR from rustc, then use our custom llc. Pipeline:
```
rustc +nightly --edition 2021 --target mcs51-unknown-none-elf.json \
    --emit=llvm-ir -C panic=abort -C opt-level=1 src/lib.rs -o out.ll
/home/liz/llvm-mcs51-build/bin/llc -mtriple=mcs51-unknown-none-elf -filetype=asm out.ll -o out.s
# adapt asm for sdas8051 → sdcc → ucsim
```

### B-3: Demo Program

A `#[no_std]` Rust function that:
1. Takes two `u8` arguments
2. Adds them and returns the sum
3. Compiles through rustc → llc → sdas8051 → sdcc → ucsim with ACC=42

```rust
#![no_std]
#![no_main]

#[no_mangle]
pub fn add(a: u8, b: u8) -> u8 {
    a.wrapping_add(b)
}
```

Plus a `run_rust_add.sh` e2e script mirroring the existing Phase 2 scripts.

### B-4: BSP Crate Skeleton (stretch goal)

A `crates/mcs51-rt` crate with:
- `#[entry]` macro pointing at `_start` symbol
- Reset vector stub (jumps to main)
- Minimal linker script for C8051F410 idata/xdata layout

This is a stretch goal if B-1 through B-3 are working.

---

## Parallelization Plan

All 5 streams are independent and can run simultaneously:

| Stream | Dependencies | Agent |
|--------|-------------|-------|
| A-1 Signed comparisons | None | `p3-signed-cmp` |
| A-2 xdata address space | None | `p3-xdata` |
| A-3 Indirect calls | None | `p3-indirect` |
| A-4 i16/i32 legalization | None | `p3-i16` |
| B Rust integration | None (uses existing llc) | `rust-integration` |

All agents merge into a final QA + staff review wave.

---

## Success Criteria

- [x] `icmp slt` works in lit test + ucsim
- [x] `xdata` load/store works in lit test + ucsim  
- [x] At least one indirect call scenario works or produces correct fatal error
- [x] `i16` add/sub works end-to-end
- [x] `#[no_std]` Rust function compiles through our `llc` to a ucsim-passing binary

---

## Architecture Constants (unchanged)

- Triple: `mcs51-unknown-none-elf`
- Data layout: `e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16`
- CC: i8 return→A; i16 return→DPTR; args R2–R7; CSR empty
