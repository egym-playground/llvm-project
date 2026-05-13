# llvm-mcs51

An LLVM backend for the MCS-51 (8051) processor family, targeting the Silicon
Labs C8051F410.

## Status

**Phases 1–5b + P6 + R4 + P7/R5 complete** — i16 software-arithmetic builtins,
no_std Rust core, UART output, Fibonacci demo, C8051F410 sub-target, and a
full Rust peripheral HAL (GPIO, UART, critical section) are all implemented
and tested.

## Target

| Property | Value |
|---|---|
| Triple | `mcs51-unknown-none-elf` |
| Data layout | `e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16` |
| Pointer size | 16-bit (DPTR), little-endian |
| Natural integer | i8 (accumulator A); i16 via DPTR |

## Implemented (Phases 1 – 5b, P6, R4)

### Phase 1 — Skeleton
- Target registration, `MCS51TargetMachine`, subtarget, `MCAsmInfo`
- TableGen register file (A, R0–R7, DPTR, SP, PC, PSW, flags)
- Instruction formats and preliminary instruction definitions
- `AsmPrinter`, `MCCodeEmitter`, `InstPrinter`
- PCREL8 fixup and `AsmBackend`

### Phase 2 — Basic C
**i8 arithmetic** — `ADD`, `SUBB`, `ANL`, `ORL`, `XRL`, `INC`, `DEC`; both
immediate and Rn operand forms.

**Register moves** — `MOV A,Rn` / `MOV Rn,A`; `copyPhysReg` for register
allocation.

**i8 calling convention** — arguments in R2–R7; i8 return value in A; i16
return value in DPTR.

**i16 / DPTR** — `MOV DPTR,#imm16`, `INC DPTR`, `MOVX A,@DPTR` /
`MOVX @DPTR,A`.

**idata memory** — `MOV A,@Ri` / `MOV @Ri,A` (indirect); `MOV A,direct`
(direct byte address).

**Branches** — `SJMP` / `LJMP` (unconditional); `JZ` / `JNZ` (zero/non-zero);
`JC` / `JNC` (carry); `CLR C`; PCREL8 fixup applied to short branches.

**Unsigned comparisons** — `icmp ult / uge / ugt / ule` lowered to
`CLR C` + `SUBB` + `JC` / `JNC`.

**Stack frame** — `PUSH dir` / `POP dir` prologue/epilogue;
`eliminateFrameIndex` rewrites frame indices to SP-relative direct addresses.

**Function calls** — `LCALL` instruction; `LowerCall`; `LowerFormalArguments`.

### Phase 3 — Signed comparisons, indirect calls, xdata, i16 arithmetic
**Signed comparisons** — `icmp slt / sgt / sle / sge` for i8; uses PSW N⊕OV
test via `EmitInstrWithCustomInserter` post-RA expansion.

**Indirect calls / branches** — `ISD::BRIND` and `ISD::CALL_IND` lowered to
`JMP @A+DPTR` using R6/R7 as temporaries.

**xdata address space** — `load` / `store` of `addrspace(2)` i8 pointers
lowered to `MOV DPTR,#addr` + `MOVX A,@DPTR` / `MOVX @DPTR,A`.

**i16 arithmetic** — `ADD` / `SUB` via `ADDC` / `SUBE` carry chains;
`zero_extend i8→i16`.

### Phase 4 — i16 comparisons, ISR, stack args, globals
**i16 unsigned comparisons** — carry-chained `SUBE` (lo byte then hi byte) +
`JC` / `JNC`; `SETUGT` / `SETULE` against constants rewritten to
`SETULT(x, k+1)` to keep the variable in A.

**`zero_extend i8→i16`** — `SUBREG_TO_REG` + zero high byte.

**ISR prologue/epilogue** — push/pop of ACC, B, PSW, DPTR; `RETI` instead of
`RET`; `MCS51CC::ISR` calling convention.

**Stack arguments** — spill / reload for functions with more than six i8
parameters; `many_args` calling convention path.

**Global-variable load/store** — `ISD::GlobalAddress` lowered to
`MOV DPTR,#global_addr` + `MOVX` / `MOV direct`.

**`insertBranch`** — unconditional `LJMP` emission for the block-placement
pass; conditional `insertBranch` not yet implemented.

### Phase 5 — BSP skeleton + software builtins + UART

#### Phase 5 / `mcs51-rt` — BSP skeleton
**`mcs51-rt` crate** — reset-vector trampoline at `0x0000`, `_start` at
`0x0033`, `entry!` macro, default interrupt-vector stubs, linker script for the
C8051F410 idata/xdata memory map.

#### Phase 5a — Native i8 multiply/divide + i16 software builtins
**Native i8 ops** — `MUL AB` (opcode `0xA4`) and `DIV AB` (opcode `0x84`)
added to TableGen; `ISD::MUL` / `ISD::UDIV` / `ISD::UREM` on `MVT::i8`
lowered via Custom handlers that copy operands into A and B.

**`mcs51-builtins` crate** — GCC-compatible libcall symbols emitted by `llc`
Expand for `MVT::i16`:

| Symbol | Operation |
|---|---|
| `__mulhi3` | signed `i16 × i16 → i16` |
| `__umulhi3` | unsigned `u16 × u16 → u16` (schoolbook + `MUL AB`) |
| `__divhi3` | signed `i16 ÷ i16` |
| `__udivhi3` | unsigned `u16 ÷ u16` (restoring long division) |
| `__modhi3` | signed `i16 % i16` |
| `__umodhi3` | unsigned `u16 % u16` |
| `__ashlhi3` | `u16 << count` |
| `__lshrhi3` | `u16 >> count` (logical) |
| `__ashrhi3` | `i16 >> count` (arithmetic) |

#### Phase 5b — UART output
**`mcs51-rt::uart`** — polling UART driver: `write_byte`, `write_bytes`,
`print_u16`; spin-waits on the TI flag in SCON (`0x98`), writes to SBUF
(`0x99`).  `mcs51-hal::uart` re-exports these for HAL consumers.

### P6 — C8051F410 sub-target
**TableGen sub-target** — `C8051F410` entry in `MCS51.td` with
`HasC8051F410` / `HasSFRPaging` feature flags.

**`include/mcs51/c8051f410.h`** — 45-peripheral SFR map: standard 8051
registers (ACC, B, PSW, SP, DPTR, Px ports, SCON/SBUF, timers, IE/IP) plus
C8051F410-specific peripherals (CLKSEL, OSCICN, FLSCL/FLKEY, VDM0CN, RSTSRC,
XBRn crossbar, PnMDIN/MDOUT/SKIP, REF0CN, ADC0, SMBus, Timer 2, PCA).
Compatible with Keil C51 and SDCC naming conventions.

### R4 — `mcs51-hal` peripheral crate
**`mcs51-hal` crate** — three modules:

| Module | API |
|---|---|
| `gpio` | `Port` enum (P0–P3); `write_port`, `read_port`, `set_pin`, `clear_pin`, `toggle_pin` |
| `uart` | thin re-export of `mcs51_rt::uart` (`write_byte`, `write_bytes`, `print_u16`) |
| `atomic` | `enter_critical` / `exit_critical` (save/restore EA); `with_critical` closure wrapper |

**Blink example** — `crates/mcs51-hal/examples/blink.rs` toggles P1.0 with a
spin-delay loop.

## Rust Crates

| Crate | Path | Purpose |
|---|---|---|
| `mcs51-rt` | `crates/mcs51-rt/` | BSP: reset vector, `entry!` macro, linker script, UART driver |
| `mcs51-builtins` | `crates/mcs51-builtins/` | GCC-compatible `__mulhi3` / `__udivhi3` / `__ashlhi3` libcalls |
| `mcs51-fibonacci` | `crates/mcs51-fibonacci/` | `#[no_std]` fib(9)=34 e2e demo |
| `mcs51-hal` | `crates/mcs51-hal/` | GPIO, UART, critical section HAL |

Build all crates (requires nightly + `build-std`):

```bash
cargo +nightly build -Z build-std=core \
  --target targets/mcs51-unknown-none-elf.json \
  --workspace
```

## Upstream Preparation (P7/R5)

P7/R5 completed three parallel tracks: deferred correctness fixes (Track A),
LLVM upstream preparation (Track B), and Rust upstream preparation (Track C).

### Track A — Deferred fixes

All Track A work is committed to `feat/mcs51-skeleton`.

| Item | Description |
|---|---|
| A1 / TT-5 | Property tests for `mcs51-builtins` (proptest, 9 suites covering `mul`/`div`/`mod` invariants) |
| A2 / CS-2 | Thread libcall chain in `lowerI16LibCall`; rename `cross_lo`/`cross_hi` (CS-5); remove dead `FeatureSFRPaging` (CN-2) |
| A3 / TT-4 | Bounded RET-search scoped to the main function body via link map (replaces the prior 256-byte linear scan) |

### Track B — LLVM upstream preparation

**Local fork:** `/home/liz/llvm-upstream/llvm-project-mcs51`, branch `feat/mcs51-backend` (local only).

The fork was created from the current LLVM `main` and contains:

- 86 files changed, 6 571 insertions
- MCS51 registered in `LLVM_ALL_TARGETS`, `Triple.h`, and `Triple.cpp`
- Full backend source tree copied under `llvm/lib/Target/MCS51/`
- 46 lit tests under `llvm/test/CodeGen/MCS51/`

No patches have been submitted to the LLVM project yet. The fork is the staging
ground for a future RFC + patch series.

**RFC draft:** `docs/llvm-rfc-mcs51.md` (committed to this repo). Not yet
posted to LLVM Discourse.

### Track C — Rust upstream preparation

**Local fork:** `/home/liz/rust-upstream/rust-mcs51-tier3`, branch
`feat/mcs51-tier3-target` (local only).

The fork registers the `mcs51_unknown_none_elf` Tier 3 target and wires
`Arch::Mcs51` into:

| File | Change |
|---|---|
| `compiler/rustc_target/src/spec/mod.rs` | `mcs51_unknown_none_elf` target spec |
| `compiler/rustc_target/src/asm/mod.rs` | `Arch::Mcs51` arm |
| `compiler/rustc_target/src/callconv/mod.rs` | `Arch::Mcs51` calling-convention arm |
| `compiler/rustc_target/src/target_features.rs` | `Arch::Mcs51` feature table |

`cargo build -p rustc_target` passes on the fork. No PR has been opened
against `rust-lang/rust`.

**Tracking issue draft:** `docs/rust-tier3-tracking-issue.md` (committed to
this repo). Not yet filed on GitHub.

### P7/R5 deliverable summary

| ID | Deliverable | Location | Status |
|---|---|---|---|
| A1 / TT-5 | `mcs51-builtins` property tests (9 suites) | `crates/mcs51-builtins/tests/` | ✅ Committed |
| A2 / CS-2,5 / CN-2 | Libcall chain thread; rename; dead-flag removal | `llvm/lib/Target/MCS51/` | ✅ Committed |
| A3 / TT-4 | Bounded RET-search via link map | `llvm/lib/Target/MCS51/` | ✅ Committed |
| B1 | LLVM fork with full backend + 46 lit tests | `/home/liz/llvm-upstream/llvm-project-mcs51` (local only) | 🟡 Local, not submitted |
| B2 | LLVM RFC draft | `docs/llvm-rfc-mcs51.md` | 🟡 Draft, not posted |
| C1 | Rust fork with `mcs51_unknown_none_elf` Tier 3 target | `/home/liz/rust-upstream/rust-mcs51-tier3` (local only) | 🟡 Local, not submitted |
| C2 | Rust Tier 3 tracking issue draft | `docs/rust-tier3-tracking-issue.md` | 🟡 Draft, not filed |

## Known Limitations

| Feature | Behavior |
|---|---|
| Signed comparisons (`icmp slt/sgt/sle/sge`) for i16 | `report_fatal_error` |
| eq / ne (`icmp eq/ne`) for i16 | `report_fatal_error` |
| Truly dynamic indirect calls (runtime function-pointer address) | `report_fatal_error` |
| Interrupt handlers that actually return with RETI | vector stubs spin forever |
| `_start` C-runtime init (SP set, `.data` copy, `.bss` zero) | not yet implemented |
| `mcs51-rt` build via stock `rustc` | blocked on upstream target registration |
| Stack arguments for i16 / i32 parameters | not implemented |
| Signed overflow / OV flag (standalone) | not used outside signed-cmp path |
| SFR paging (`sfr_paging.ll` lit test) | stub only — `__sfr_page` intrinsic not yet wired |

## Building

The build requires CMake ≥ 3.20 and Ninja (or GNU Make).

```bash
# From the worktree root
cmake -S llvm -B build \
  -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DLLVM_TARGETS_TO_BUILD="MCS51;X86" \
  -DLLVM_ENABLE_ASSERTIONS=ON

ninja -C build llc llvm-mc llvm-objdump
```

A pre-configured `build/` directory is committed; if it is present you can run
`ninja -C build llc` directly.

## Testing

### LLVM FileCheck / lit regression tests

```bash
# Run the full MCS51 CodeGen suite
ninja -C build check-llvm-codegen-mcs51

# Or with llvm-lit directly
build/bin/llvm-lit llvm/test/CodeGen/MCS51/
```

The test suite covers (one `.ll` file per feature area):

| File | What it tests |
|---|---|
| `arith8.ll` / `arith8_obj.ll` | i8 ADD/SUBB/ANL/ORL/XRL/INC/DEC |
| `arith16.ll` | i16 ADD/SUB via carry chains |
| `logic8.ll` | bitwise ANL/ORL/XRL |
| `inc_dec.ll` | INC/DEC Rn and direct forms |
| `branch.ll` / `branch_obj.ll` | SJMP/LJMP/JZ/JNZ |
| `branch_lt.ll` / `branch_lt_obj.ll` | unsigned icmp ult/uge/ugt/ule → SUBB+JC/JNC |
| `branch16.ll` | i16 unsigned comparisons → SUBE carry chain |
| `branch16_ule_crash.ll` | regression: SETULE constant-boundary edge cases |
| `branch_ne.ll` / `branch_ne_imm.ll` | icmp ne lowering |
| `branch_chain.ll` | chained conditional branches |
| `branch_signed.ll` | signed icmp slt/sgt/sle/sge → PSW N⊕OV |
| `branch_indirect.ll` | indirect branch via JMP @A+DPTR |
| `dptr.ll` | MOV DPTR/#imm, INC DPTR, MOVX |
| `mem_idata.ll` / `mem_idata_obj.ll` | MOV A,@Ri / MOV @Ri,A / MOV A,direct |
| `mem_xdata.ll` | xdata addrspace(2) load/store via MOVX @DPTR |
| `frame.ll` / `frame_obj.ll` | stack frame, PUSH/POP prologue/epilogue |
| `call.ll` / `call_obj.ll` | LCALL, i8/i16 arguments and returns |
| `call_global.ll` | call to a global-scope function |
| `call_indirect.ll` | indirect call via JMP @A+DPTR |
| `call_indirect_unsupported.ll` | truly dynamic indirect call → fatal error |
| `call_chain.ll` | chained calls |
| `many_args.ll` | >6 i8 arguments via stack spill |
| `i32_arg.ll` | i32 argument splitting |
| `main_i32_ret.ll` | main() returning i32 (truncated to i8 in A) |
| `isr.ll` | ISR prologue/epilogue, RETI |
| `globals.ll` / `globals_xdata.ll` | global variable load/store |
| `zext.ll` | zero_extend i8→i16 |
| `full_fn.ll` | full function with multiple features |
| `if_call.ll` | conditional branch around call |
| `spill_test.ll` / `spill_multi.ll` | register spill/reload |
| `push_acc_obj.ll` | PUSH ACC direct-address encoding |
| `ret42.ll` / `ret42_obj.ll` | end-to-end `return 42` smoke test |
| `two_arg_add.ll` | two-argument i8 add function |
| `mul_i8.ll` | i8 multiply → `MUL AB` |
| `div_i8.ll` | i8 divide → `DIV AB` |
| `mul_i16_libcall.ll` | i16 mul/shl expand to `__mulhi3` / `__ashlhi3` |
| `sfr_access.ll` | SFR write emits `MOV direct, A` |

### End-to-end simulator tests

All e2e tests require the `s51` (ucSim) 8051 simulator.  Set `BUILD_DIR` to the
`llc` build directory and run from the worktree root:

```bash
BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_<name>.sh
```

| Script | What it tests | Expected result |
|---|---|---|
| `run_ret42.sh` | `return 42` compiled from C | ACC = 42 |
| `run_rust_add.sh` | Rust `add(a, b)` via rustc→llc pipeline | ACC = expected sum |
| `run_mul16_test.sh` | `3 × 14 = 42` using `__mulhi3` libcall | ACC = 42 |
| `run_uart_test.sh` | UART prints `"42\n"` via `write_bytes` | stdout = "42\n" |
| `run_fibonacci_test.sh` | `fib(9) = 34` in `#[no_std]` Rust | ACC = 34 |

Exit code 77 from any script means `s51` was not found (test skipped).

## References

- [P5a–R4 Design Spec](docs/superpowers/specs/2026-05-11-p5a-r4-builtins-libc-hal-design.md)
- [Phase 3 + Rust Integration Design](docs/superpowers/specs/2026-05-11-phase3-rust-integration-design.md)
- [AVR backend](llvm/lib/Target/AVR/) — primary structural reference
- [llvm-z80](https://github.com/llvm-z80/llvm-z80) — architecture reference for fork-based 8-bit LLVM backends
- [MCS-51 Architecture Reference](https://www.keil.com/support/man/docs/is51/) — ISA and memory model
- [Silicon Labs C8051F41x Reference Manual Rev 1.4](https://www.silabs.com/) — SFR map source
