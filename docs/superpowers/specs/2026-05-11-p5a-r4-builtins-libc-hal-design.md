# P5a–R4: Builtins, libc, C8051 Sub-target, and Rust HAL Design

**Date:** 2026-05-11
**Branch:** `feat/mcs51-skeleton`
**Status:** Implementation complete — all waves (P5a, R2, P5b, R3, P6, R4) landed
in commits f23e10c6b – b37c8e668.

> **API drift note (R4 gpio):** The implemented `gpio` module API differs from
> the spec.  The spec listed `set_pin_high`, `set_pin_low`, `read_pin`; the
> actual crate exposes `write_port`, `read_port`, `set_pin`, `clear_pin`,
> `toggle_pin`.  The implementation is a strict superset; no callers exist yet.
> Update any future HIL tests and R5 references to use the actual names.

---

## Context

Phases 1–4 and BSP skeleton (P5 crate stub) are complete: 43/43 lit tests, 9/9 e2e tests. The
backend correctly `Expand`s `i16 MUL/UDIV/SDIV/SHL/SRL/SRA` (emitting libcalls) but no library
provides those functions. The Rust pipeline works via `rustc --emit=llvm-ir` → `llc` → `sdas8051`
→ `sdcc` → `ucsim`.

This spec covers the next four waves to reach feature parity with SDCC for single-file C programs
and a `#[no_std]` Rust demo.

---

## Goals

| Wave | Phases | Output |
|------|--------|--------|
| 1 (parallel) | P5a + R2 | Software builtins; `cargo build` compiles `no_std` |
| 2 (parallel) | P5b + R3 | `printf`-style output; Fibonacci in Rust in uCSim |
| 3 (parallel) | P6 + R4 | C8051F410 SFR map + peripheral HAL crate |

---

## P5a — Software Arithmetic Builtins

### Part 1: Backend — native i8 MUL/DIV and shifts

The 8051 has three hardware multiply/divide instructions:
- `MUL AB` — 8×8 unsigned multiply → 16-bit result in B:A
- `DIV AB` — 8÷8 unsigned divide → quotient in A, remainder in B
- `CLR C` + `RRC A` — rotate-right-through-carry (1-bit right shift)
- `CLR C` + `RLC A` — rotate-left-through-carry (1-bit left shift)

Add to `MCS51InstrInfo.td`:
- `MUL_AB` — maps to `ISD::MUL, MVT::i8`; result in A (low byte)
- `DIV_AB` — maps to `ISD::UDIV, MVT::i8`; quotient in A
- `RRC_A` — right shift A by 1 through carry
- `RLC_A` — left shift A by 1 through carry

Lower `ISD::MUL, MVT::i8` → `MUL_AB` (Custom); `ISD::UDIV, MVT::i8` → `DIV_AB` (Custom).
i8 shifts: lower `ISD::SHL/SRL/SRA, MVT::i8` via loop using `RLC_A`/`RRC_A`.

Mark `ISD::MUL, MVT::i16` and friends as `Expand` (already done — LLVM emits libcalls).

### Part 2: `mcs51-builtins` crate

New crate at `crates/mcs51-builtins/`. No `std`, no `core` (avoids R2 dependency). Exposes:

| Symbol | Operation |
|--------|-----------|
| `__mulhi3` | signed i16 × i16 → i16 (delegates to `__umulhi3`) |
| `__umulhi3` | unsigned u16 × u16 → u16 via schoolbook with MUL AB |
| `__divhi3` | signed i16 ÷ i16 (sign-adjust + `__udivhi3`) |
| `__udivhi3` | unsigned u16 ÷ u16 (long division by 8-bit chunks) |
| `__modhi3` | signed i16 % i16 |
| `__umodhi3` | unsigned u16 % u16 |
| `__ashlhi3` | u16 << u8 (shift count) |
| `__lshrhi3` | u16 >> u8 logical |
| `__ashrhi3` | i16 >> u8 arithmetic |

Schoolbook multiplication uses native i8 MUL (which the backend lowers to `MUL AB`):
- split a, b into lo/hi bytes
- result = (a_lo × b_lo) + ((a_lo × b_hi + a_hi × b_lo) << 8) — truncated to 16 bits

All functions `#[no_mangle] unsafe extern "C"`, compiled with `opt-level = "s"`.

**Linking for C programs:** SDCC link step gets `mcs51-builtins.rel` added to link command.
**Linking for Rust programs:** `mcs51-builtins` is a dependency of `mcs51-rt`.

### DoD
- Lit test: `mul_i16.ll` — `icmp`/`mul i16` emits `call __mulhi3`
- Lit test: `shift_i16.ll` — `shl i16` emits `call __ashlhi3`
- E2e: `mul16_test` — `3 × 14 = 42` runs correctly in uCSim
- All 43/43 existing lit tests still pass

---

## R2 — Rust `core` Compiles

### Approach

Use `cargo +nightly build -Z build-std=core --target targets/mcs51-unknown-none-elf.json`.
This compiles `core` from source for our target, bypassing the upstream registration requirement.

### Workspace setup

Create workspace `Cargo.toml` at repo root listing `crates/mcs51-rt` and `crates/mcs51-builtins`.
Add `.cargo/config.toml` with `[target.mcs51-unknown-none-elf] linker = "sdcc"` and
`rustflags = ["-C", "link-arg=--model-small"]`.

### DoD
- `cargo +nightly build -Z build-std=core -p mcs51-rt --target targets/mcs51-unknown-none-elf.json` succeeds
- Produces `.ll` file without errors

---

## P5b — libc / UART output

### Approach

Minimal UART driver directly in `mcs51-rt`, no external library dependency:

- `SBUF` SFR at direct address `0x99`, `TI` bit in `SCON` at `0x98` bit 1
- `write_byte(b: u8)`: spin-wait on `TI`, write to SBUF, clear `TI`
- `write_str(s: &[u8])`: call `write_byte` for each byte

For uCSim: the `s51` simulator wires UART0 output to stdout; writing to SBUF appears on the terminal.

A thin `printf`-like `print_int(v: u16)` renders decimal digits via `__udivhi3` + `write_byte`.

**C side**: expose `putchar` and a minimal `printf("%d", n)` stub as C via a header + `.c` file
compiled with SDCC; linked via SDCC's normal `printf` from `libsdcc`.

### DoD
- E2e: `uart_test` — program prints "42\n" to uCSim serial; test captures it from stdout
- Lit test: `putchar_call.ll` — call to `_putchar` emits correct SBUF store sequence

---

## R3 — `#[no_std]` Rust Fibonacci in uCSim

Recursive Fibonacci using only addition (no multiply). Depends on R2 + P5a.

New crate `crates/mcs51-fibonacci/` with `entry!(main)` and recursive `fib(n: u8) -> u8`.
E2e test: `fib(9) = 34` — run via `run_fibonacci_test.sh`.

### DoD
- `cargo +nightly build -Z build-std=core -p mcs51-fibonacci` compiles
- `run_fibonacci_test.sh` PASS (ACC = 34)

---

## P6 — C8051F410 Sub-target

### SFR Access

The 8051 direct-byte address space covers SFRs at `0x80`–`0xFF`. Access is already possible via
`MOV direct, A` / `MOV A, direct`. P6 adds:

1. **SFR paging**: SFRPAGE register at `0xA7`; write page before accessing paged SFRs.
   A compiler intrinsic `__sfr_page(page)` emits `MOV 0xA7, #page`.

2. **`c8051f410.h` compatibility header** — maps Keil `sfr`/`sbit`/`sfr16` keywords:
   ```c
   #define sfr volatile __attribute__((address_space(1)))
   #define sbit volatile __attribute__((address_space(3)))  // bit AS
   ```

3. **Sub-target feature flags** in `MCS51Subtarget.td`: `HasC8051F410`, `HasSFRPaging`.

4. **45-peripheral SFR map** as a generated header from the Keil datasheet analysis.

### HIL test infrastructure (stub)

Skeleton `tests/hil/` directory with a `README.md` explaining how to flash and test on real
hardware. Actual tests are out of scope for this wave but the directory structure is in place.

### DoD
- `clang --target=mcs51-c8051f410 -I include` compiles C programs using SFR names from `c8051f410.h`
- Lit test: `sfr_access.ll` — SFR write emits correct `MOV direct, A`
- Lit test: `sfr_paging.ll` — paged SFR access emits `MOV 0xA7, #page; MOV direct, A`

---

## R4 — `mcs51-hal` Peripheral Crate

New crate `crates/mcs51-hal/` exposing:

| Module | API |
|--------|-----|
| `gpio` | `Port::P0..P3`; `set_pin_high/low`; `read_pin` |
| `uart` | `Uart0::write_byte`; `Uart0::read_byte_blocking` |
| `atomic` | `critical_section` wrapper using `CLR EA`/`SETB EA` |

Blinky example: `examples/blink.rs` — toggles P1.0 every 500ms using a spin-delay.

Depends on P6 (SFR names) and R3 (build system, no_std).

### DoD
- `cargo +nightly build -Z build-std=core -p mcs51-hal` compiles
- E2e: `blink_sim_test` — simulates 3 toggles in uCSim, reads P1 SFR state

---

## Dependency Summary

```
P5a ─────┐
R2  ─────┤───► P5b + R3 ──► P6 + R4 (done)
         │
(P3+P4) ─┘
```

Wave 1 (P5a || R2) → Wave 2 (P5b || R3) → Wave 3 (P6 || R4)
