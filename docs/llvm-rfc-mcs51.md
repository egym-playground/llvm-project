# [RFC] New Backend: MCS-51 (8051) processor family

**Author:** elizabethshirley
**Date:** 2026-05-12
**Status:** Draft — not yet submitted to LLVM Discourse
**Fork branch:** https://github.com/elizabethshirley/llvm-project/tree/feat/mcs51-backend

---

## Motivation

The MCS-51 (Intel 8051) is one of the most widely deployed 8-bit
microcontroller families, with billions of units in industrial, medical,
and consumer applications. The Silicon Labs C8051F410 is a modern 8051
derivative with 25 MHz operation, 64 KB flash, and 4 KB SRAM.

The dominant C toolchain for 8051, Keil C51, is proprietary and expensive.
SDCC is open-source but has no LLVM/Clang integration, making it unavailable
to projects that rely on LLVM for sanitizers, LTO, or Rust (rustc).

This RFC proposes adding an MCS-51 backend to LLVM that:
1. Enables Clang to target 8051 hardware as an open Keil C51 alternative
2. Enables rustc to support `mcs51-unknown-none-elf` as a Tier 3 target
3. Provides a foundation for SDCC-compatible code generation

## Prior art in LLVM

- **AVR backend** — successfully upstreamed; similar 8-bit architecture
  (Harvard, accumulator-oriented). Used as the structural reference.
- **M68k backend** — upstreamed 2021; recent reference for the contribution process.
- **llvm-z80** community fork — not upstreamed, shows 8-bit target community appetite.
- **llvm-mos** (6502) — out-of-tree; another modern 8-bit backend example.

## Architecture

The 8051 ISA has:
- 8 general-purpose registers R0–R7 (in 4 banked sets)
- Accumulator (A/ACC) and B register for MUL AB / DIV AB
- 16-bit DPTR for indirect external memory (MOVX)
- 128-byte internal RAM (idata, direct-addressed)
- 64 KB external data space (xdata, MOVX)
- 64 KB code space

**Data layout:** `e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8`

**Calling convention** (SDCC-compatible):
- First 4 i8 arguments: R6, R5, R4, R3
- i8 return: R6; i16 return: DPL:DPH (DPTR)
- No callee-saved registers (all caller-saved)

**Address spaces:**
- `addrspace(0)` / `addrspace(1)` = idata (direct)
- `addrspace(2)` = xdata (MOVX A,@DPTR)

## Current implementation status

- 46 lit tests (`llvm/test/CodeGen/MCS51/`)
- 5 end-to-end tests validated against uCSim 8051 simulator
- Native i8 MUL AB / DIV AB instruction lowering
- i16 arithmetic via carry-chain ADDC/SUBE + software builtins
  (`__mulhi3`, `__udivhi3`, `__ashlhi3` etc.)
- ISR prologue/epilogue with RETI and register bank save/restore
- Global variables in idata and xdata address spaces
- C8051F410 sub-target (`llc -mcpu=c8051f410`) with SFR header
- Companion Rust crates: `mcs51-rt`, `mcs51-builtins`, `mcs51-hal`

## Known limitations (areas for community help)

- No 32-bit or floating-point support (Expand; no builtins yet)
- SJMP relaxation not implemented (all branches are LJMP — 3 bytes vs 2)
- No MC-layer assembler/disassembler (no inline asm parsing)
- No Clang driver integration yet
- Hardware validation is simulator-only (uCSim)
- No SDCC `printf` / `libc` integration

## Testing and CI

Tests require uCSim (`apt install ucsim`) and SDCC (`apt install sdcc`).
For this draft branch, validation is driven by the lit suite under
`llvm/test/CodeGen/MCS51/` plus simulator-backed end-to-end checks.

Tier 3 LLVM CI: build-only, no performance benchmarks required.

## Maintenance

This backend is developed as an open-source Keil C51 alternative.
The author is seeking co-maintainers. The backend follows LLVM's
patch-based contribution workflow (Phabricator / GitHub PR).

## Open questions for reviewers

1. Should the target triple use `mcs51` or `8051` as the arch string?
   (`mcs51-unknown-none-elf` vs `8051-unknown-none-elf`)
2. Is a custom `CallingConv::CC_SDCC` ID appropriate, or should we use
   a `cc_sdcc` attribute on the calling convention?
3. Should xdata be `addrspace(1)` (matching SDCC) or `addrspace(2)`
   (our current choice, matching the AVR `__memx` convention)?
