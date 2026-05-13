# Tracking issue: mcs51-unknown-none-elf (Tier 3 target)

**Target triple:** `mcs51-unknown-none-elf`
**Architecture:** MCS-51 (Intel 8051) — 8-bit Harvard, 16-bit pointers
**PR:** (not yet submitted)
**RFC:** (not yet posted to internals.rust-lang.org)

---

## What is this target?

The MCS-51 (8051) is a widely-deployed 8-bit microcontroller family with
billions of units in use across industrial, medical, and consumer applications.
The Silicon Labs C8051F410 is a modern derivative with 25 MHz operation,
64 KB flash, and 4 KB SRAM.

This target enables Rust programs compiled with `rustc` to run on 8051
hardware, using a custom LLVM backend developed at
<https://github.com/elizabethshirley/llvm-project/tree/feat/mcs51-backend>.

## Status

- [ ] LLVM backend merged upstream (currently in fork — see companion RFC)
- [x] Target spec added to rustc (this PR)
- [ ] `core` compiles for the target (blocked on LLVM merge)
- [ ] `rustup target add mcs51-unknown-none-elf` works
- [ ] CI testing in place (Tier 3 = best-effort, no required CI)

## Limitations

- No `std` — bare-metal only (`#![no_std]`)
- No atomic CAS — use `portable-atomic` crate
- No floating point
- Requires custom LLVM build until backend is upstreamed
- `cargo -Z build-std` requires nightly + custom LLVM build

## Companion crates

| Crate | Description |
|---|---|
| `mcs51-rt` | BSP skeleton (reset vector, `entry!` macro) |
| `mcs51-hal` | GPIO, UART, critical section |
| `mcs51-builtins` | Software arithmetic (`__mulhi3`, `__udivhi3`, etc.) |

## Tier 3 policy compliance

Per the [Rust target tier policy](https://doc.rust-lang.org/rustc/target-tier-policy.html):
- No CI required for Tier 3
- Maintained on best-effort basis
- Author commits to reviewing issues and PRs related to this target
- No host tools (`host_tools: false`)
- No `std` (`std: false`)

## Target spec summary

| Field | Value |
|---|---|
| LLVM triple | `mcs51-unknown-none-elf` |
| `pointer_width` | 16 |
| `arch` | `mcs51` |
| `os` | `none` |
| `panic_strategy` | abort |
| `atomic_cas` | false |
| linker | `sdcc` |
| data layout | `e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8` |

## References

- LLVM RFC: `docs/llvm-rfc-mcs51.md` in development repo
- Development repo: <https://github.com/elizabethshirley/llvm-mcs51>
- LLVM fork branch: <https://github.com/elizabethshirley/llvm-project/tree/feat/mcs51-backend>

cc @compiler-team @wg-embedded
