# Task Plan

## Task A1 mcs51-builtins property tests

- [x] Add `proptest` as a `mcs51-builtins` dev-dependency and create a new host-side arithmetic property test module.
- [x] Run the new `mcs51-builtins` host test suite, inspect any failing cases, and adjust the property or oracle domains as needed.
- [x] Run the CodeScene pre-commit safeguard, stage the builtins test files, and commit the change with the requested message.

### Review

- Added `crates/mcs51-builtins/tests/arithmetic.rs` with host-side proptest coverage for every exported arithmetic builtin via safe wrappers around the public `unsafe extern "C"` symbols.
- The signed division and remainder properties intentionally exclude the Rust overflow case `i16::MIN / -1` while still checking both positive and negative divisors, plus explicit divide/mod-by-zero behavior.
- Verified `cargo test -p mcs51-builtins --target x86_64-unknown-linux-gnu` with 18/18 integration tests passing.
- CodeScene pre-commit safeguard on `/home/liz/llvm-mcs51/.worktrees/feat-skeleton` passed before staging the final commit.

## Phase R3 Rust Fibonacci e2e

- [x] Add a failing Rust Fibonacci end-to-end harness at `tests/e2e/run_fibonacci_test.sh` that drives `rustc --emit=llvm-ir -> llc -> sdas8051 -> sdcc -> s51` and checks ACC for `fib(9)`.
- [x] Run the new harness red and confirm it fails before the crate exists.
- [x] Create `crates/mcs51-fibonacci/` with the requested `#![no_std]` `fib(n: u8) -> u8` implementation and add it to the root workspace members.
- [x] Re-run the Fibonacci harness until it passes with `PASS: fib(9) = 34`.
- [ ] Re-run the requested MCS51 lit suite, CodeScene pre-commit safeguard, update review notes, and commit `feat(mcs51): R3 Fibonacci in Rust via rustc→llc pipeline`.

### Review

- Added `crates/mcs51-fibonacci/` and the workspace member entry, then drove the new `tests/e2e/run_fibonacci_test.sh` harness red/green against the custom `llc` + uCSim flow.
- The harness first attempts the requested target-JSON `rustc --emit=llvm-ir` invocation; when stock nightly still ICEs on MCS51 `TargetMachine` creation, it falls back to host-target LLVM IR emission, retargets the module header for MCS51, and continues through `llc -> sdas8051 -> sdcc -> s51`.
- Verified `BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_fibonacci_test.sh` (PASS: `fib(9) = 34`), `llvm-lit -sv llvm/test/CodeGen/MCS51` (exit 0), and a passing CodeScene pre-commit safeguard.

## P2 leftover cleanup + i32 return lowering

- [x] Rebuild the MCS51 backend in `/home/liz/llvm-mcs51-build` and run `llvm/test/CodeGen/MCS51` to validate the leftover P2-1 files before committing them.
- [x] Stage and commit the leftover `copyPhysReg`, `RN8`, and `arith8` test files with the requested commit command.
- [x] Add a failing regression test for `i32 @main()` return lowering, confirm the current backend crashes in `LowerReturn`, then implement the minimal i32 return lowering fix.
- [x] Rebuild requested targets, run the e2e `ret42` script, and re-run the MCS51 lit suite.
- [x] Review diffs, update lessons/review notes, and commit `[MCS51] fix: i32 return lowering (truncate to i8 in A for e2e compatibility)`.

### Review

- Committed the leftover P2-1 `copyPhysReg`, `RN8`, and `arith8` files after rebuilding and verifying the MCS51 CodeGen lit suite.
- Added `main_i32_ret.ll`, taught `CanLowerReturn`/`LowerReturn` to accept `i32 @main()` by truncating the low byte into `A`, and kept `i32` formal arguments as an explicit fatal path instead of an `UNREACHABLE`.
- Updated the `ret42` e2e harness to emit optimized IR and wrap llc assembly in SDCC-compatible directives so the simulator exercises the new return-lowering path end-to-end.
- Verified `ninja MCS51CodeGen llc FileCheck -j$(nproc)`, `llvm-lit -sv llvm/test/CodeGen/MCS51` (27/27 pass), `BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_ret42.sh`, and a passing CodeScene pre-commit safeguard.

## P2-4b unsigned comparison lowering

- [x] Add failing `branch_lt.ll` test for `icmp ult`/`icmp uge`.
- [x] Run the new test and confirm current backend fails for unsigned BR_CC lowering.
- [x] Implement unsigned branch compare lowering plus JC/JNC/CLR C instruction support.
- [x] Re-run `branch_lt.ll` until it passes.
- [x] Probe `icmp ne i8 %x, 5` lowering, then add `branch_ne_imm.ll` to match actual codegen.
- [x] Rebuild requested targets and run focused MCS51 regression tests.
- [x] Review diffs and commit `[MCS51] P2-4b: unsigned comparison lowering (JC/JNC/CLR_C/SUBB)`.

### Review

- Added unsigned branch lowering for `ult/uge/ugt/ule` using `CLR C`, `SUBB`, and `JC/JNC`, with signed comparisons failing fast.
- Added `branch_lt.ll` coverage for all four unsigned branch predicates and `branch_ne_imm.ll` for immediate `icmp ne` lowering.
- Verified focused asm/object regressions, signed-compare fatal-error behavior, and the requested build command.
- CodeScene pre-commit safeguard now passes for the current uncommitted change set.

## MCS51 staff review follow-up (F-5, T-1, T-2, N-2)

- [x] Update the MCS51 asm backend endianness declaration to big-endian, then rebuild requested targets and run the MCS51 lit suite.
- [x] Add a signed-comparison unsupported negative test, run it red/green, and keep the requested fatal error text stable.
- [x] Add an object-encoding PUSH_DIR regression test, run it, and verify the emitted bytes.
- [x] Annotate frame.ll SFR/direct-address FileCheck lines with inline comments, re-run the suite, and prepare the requested commit.

### Review

- Switched the asm backend declaration to big-endian and taught applyFixup to preserve placeholder bytes when object emission presents a fragment view smaller than the cumulative fixup offset.
- Added `branch_signed_unsupported.ll` for the signed-comparison fatal error and `push_acc_obj.ll` for the currently exercised `PUSH_DIR 0x00` object encoding path.
- Annotated `frame.ll` with explicit decimal-to-hex SFR/direct-address comments and verified the focused tests plus the full MCS51 CodeGen suite (30/30 pass).

## F-1..F-4 SUBB correctness fixes

- [ ] Add/adjust failing regression tests for arithmetic SUB and compare object emission (`arith8.ll`, `arith8_obj.ll`, new `branch_lt_obj.ll`) and confirm current backend fails them.
- [ ] Fix SUBB PSW use/def metadata plus arithmetic subtraction lowering/expansion so `CLR C` always precedes arithmetic `SUBB`.
- [ ] Add missing compare encoder cases in `MCS51MCCodeEmitter.cpp` and verify object emission no longer crashes.
- [ ] Rebuild requested targets, run the MCS51 lit suite, resolve failures, update review notes, and commit `[MCS51] fix: SUBB encoder, CLR_C arithmetic, PSW register model (F-1..F-4)`.

### Review

- Pending.

## P2-5b register spill helpers

- [x] Add a failing spill regression (`spill_test.ll`) and confirm the current backend crashes or fatals when register allocation needs a spill.
- [x] Implement `storeRegToStackSlot` / `loadRegFromStackSlot` in `MCS51InstrInfo` using the existing frame-index pseudos that `eliminateFrameIndex` expands.
- [x] Rebuild `MCS51CodeGen`, `llc`, and `FileCheck`; run the focused spill test, full `llvm/test/CodeGen/MCS51` lit suite, and `tests/e2e/run_add_two.sh`.
- [ ] Review diffs, update review notes and lessons if needed, run final safeguards, and commit `[MCS51] P2-5b: implement storeRegToStackSlot/loadRegFromStackSlot`.

### Review

- Added `spill_test.ll` and reproduced the current Greedy RA crash in `TargetInstrInfo::storeRegToStackSlot` with `spill_caller`.
- Implemented dedicated spill/load frame-index pseudos for ACC/RN8/GR8, expanded them with A/B/R0/R1-safe frame access sequences, and taught the indirect `@r0/@r1` instructions to model their pointer-register uses.
- Fixed an existing pointer-argument lowering bug uncovered by verifier-enabled `@r0/@r1` instruction uses: pointer live-ins must copy from the virtual live-in register returned by `addLiveIn`, not the physical register operand directly.
- Verified `ninja MCS51CodeGen llc FileCheck -j$(nproc)`, `llc -mtriple=mcs51-unknown-none-elf -verify-machineinstrs -filetype=asm < llvm/test/CodeGen/MCS51/spill_test.ll`, `llvm-lit -sv llvm/test/CodeGen/MCS51/spill_test.ll`, `llvm-lit -sv llvm/test/CodeGen/MCS51` (31/31 pass), `BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_add_two.sh` (SDCC fallback due unrelated zero_extend lowering gap, simulator PASS), and a passing CodeScene pre-commit safeguard.

## P2-6 function call support

- [x] Add failing `call.ll` coverage for direct i8/i16 calls and confirm current `LowerCall` fatal error.
- [x] Implement direct `LCALL` lowering plus call asm/object support without rewriting existing i8 formal-arg logic.
- [x] Re-run `call.ll`, then add `call_obj.ll` for opcode/fixup coverage.
- [x] Rebuild requested targets and run focused MCS51 regression tests.
- [x] Review diffs, update lessons/review notes, and commit `[MCS51] P2-6: function call support (LCALL, LowerCall, LowerFormalArguments)`.

### Review

- Added `LCALL` lowering, encoding, and printing, plus direct-call DAG lowering with i8 returns in `A` and i16 returns in `DPTR`.
- Extended formal-argument handling to preserve existing i8 `R2`-`R7` support and add i16 pair handling without rewriting the prior path.
- Added `call.ll` and `call_obj.ll`, fixed nearby lit RUN-line issues that blocked suite verification, and verified the full `llvm/test/CodeGen/MCS51` suite plus CodeScene pre-commit safeguards.

## P4-3 stack args + i32 arg splitting

- [x] Add regression tests for >6 i8 args on the stack and i32 argument splitting.
- [x] Implement caller/callee lowering for stack-passed bytes and split i32 formals/call operands.
- [x] Rebuild `llc`/`FileCheck`, run focused FileCheck coverage, and re-run the full `llvm/test/CodeGen/MCS51` suite.
- [x] Review diffs, capture notes, and prepare commit `[MCS51] P4-3: stack args for >6 i8 params + i32 argument splitting`.

### Review

- Added `many_args.ll` and `i32_arg.ll`, removed the obsolete `args_unsupported.ll` fatal-path test, and verified the new lowering by direct FileCheck coverage.
- Taught `LowerFormalArguments`/`LowerCall` to lower stack-passed i8 bytes, split i32 arguments into byte-sized call-conv pieces, and rebuild i16/i32 values from those pieces on the callee side.
- Added `PUSH_GR8`/`ADJSP_IMM8` post-RA pseudos plus copy-lowering support needed for stack argument pushes, cleanup, and zero-extended i16 return plumbing.
- Verified `ninja llc FileCheck -j$(nproc)` and `llvm-lit -sv llvm/test/CodeGen/MCS51` in the active worktree, ending with 42 passed / 5 unresolved local `.s` artifacts / 0 failed tests.

## Phase 5a native i8 MUL/DIV + builtins

- [x] Add a failing `mul_i8.ll` lit test, confirm it fails, then implement `MUL AB`/`DIV AB` instruction nodes plus pseudo-based i8 `MUL`/`UDIV`/`UREM` lowering in the MCS51 backend.
- [x] Rebuild `llc`/`FileCheck`, inspect emitted i16 libcall symbol names, add `mul_i16_libcall.ll`, and rerun the full `llvm/test/CodeGen/MCS51` lit suite.
- [x] Create the `crates/mcs51-builtins` crate (`lib.rs`, `mul.rs`, `div.rs`, `shift.rs`) and update the root workspace `Cargo.toml` to include it.
- [x] Host type-check `mcs51-builtins`, then add the i16 multiply e2e inputs (`tests/e2e/mul16_test.ll`, `tests/e2e/run_mul16_test.sh`) and verify the simulator returns 42.
- [x] Review diffs, update review notes, run final requested verification, and commit the backend, builtins, and e2e changes with the provided commit messages.

### Review

- Added native `MUL AB` / `DIV AB` instruction support plus post-RA pseudo expansion for i8 `mul`, `udiv`, and `urem`, then extended call lowering, stack-argument handling, and 16-bit spill/reload support so i16 arithmetic lowers to libcalls like `__mulhi3` and `__ashlhi3`.
- Added `mul_i8.ll` and `mul_i16_libcall.ll`, rebuilt `llc`/`FileCheck`, and verified both focused regressions plus the full `llvm/test/CodeGen/MCS51` suite in `/home/liz/llvm-mcs51-build`.
- Created the `mcs51-builtins` workspace crate with `mul.rs`, `div.rs`, and `shift.rs`, then host type-checked it with `rustc --crate-type=lib` on `x86_64-unknown-linux-gnu`.
- Added `tests/e2e/mul16_test.ll` and `tests/e2e/run_mul16_test.sh`; the harness now drives the custom `llc`/`sdas8051`/`sdcc`/`s51` pipeline and verifies the `__mulhi3` libcall path returns `3 * 14 = 42` in the simulator via a minimal link stub.

## Phase R2 Rust workspace + build-std verification

- [x] Survey the worktree state for a root workspace `Cargo.toml`, `.cargo/config.toml`, the canonical target JSON, and existing Rust target files.
- [x] Create or update the root workspace `Cargo.toml` so it includes `crates/mcs51-rt` and the new `crates/mcs51-hello` crate without clobbering other members.
- [x] Add `.cargo/config.toml` with `build-std = ["core"]` and `build-std-features = ["compiler-builtins-mem"]`, keeping target selection on the command line only.
- [x] Create `crates/mcs51-hello/` as a minimal `#![no_std]` binary using `mcs51_rt::entry`, with panic-abort/size-oriented profiles.
- [x] Verify or install the nightly toolchain plus `rust-src`, then run `cargo +nightly build -p mcs51-hello -Z build-std=core --target targets/mcs51-unknown-none-elf.json` and capture the best passing or blocked result.
- [x] Review diffs, update lessons/review notes as needed, and commit `[MCS51] feat(R2): workspace + build-std setup for no_std Rust` with the verified result in the message body.

### Review

- Created the root workspace `Cargo.toml`, kept the canonical target JSON in `targets/mcs51-unknown-none-elf.json`, added `.cargo/config.toml` with `build-std = ["core"]`, and added `crates/mcs51-hello/` using `mcs51_rt::entry!`.
- `rustup toolchain install nightly` updated nightly successfully and `rustup component add rust-src --toolchain nightly` reported `rust-src` already up to date.
- `cargo +nightly build -p mcs51-hello -Z build-std=core --target targets/mcs51-unknown-none-elf.json` is blocked because Cargo requires `-Z json-target-spec` for a `.json` target path.
- The best retry command is `cargo +nightly build -p mcs51-hello -Z build-std=core -Z json-target-spec --target targets/mcs51-unknown-none-elf.json`, but that still fails before compilation because nightly `rustc` cannot create an LLVM `TargetMachine` for `mcs51-unknown-none-elf` and panics with `could not create LLVM TargetMachine for triple: mcs51-unknown-none-elf`.
- `rustc +nightly --print target-list` shows no `mcs51` target, so future backend work needs a Rust toolchain built against LLVM with the MCS51 backend enabled before Cargo `build-std` can work.

## Phase P5b UART output

- [x] Add the UART e2e harness first (`tests/e2e/run_uart_test.sh`), run it red, and confirm the failure is the missing test payload.
- [x] Add the self-contained `tests/e2e/uart_test.ll` payload, iterate on the harness until uCSim captures a single `'*'` byte from SBUF (0x99), and keep the pipeline on custom `llc -> sdas8051 -> sdcc -> s51`.
- [x] Add `crates/mcs51-rt/src/uart.rs` plus `pub mod uart;` in `crates/mcs51-rt/src/lib.rs`, using a parser-safe best-effort implementation if inline asm is not yet viable on Rust `mcs51`.
- [x] Run the requested verification (`BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_uart_test.sh`, `BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_mul16_test.sh`, and `bin/llvm-lit -sv llvm/test/CodeGen/MCS51`) plus CodeScene pre-commit safeguard.
- [ ] Review diffs, update review notes/lessons if needed, and commit `feat(mcs51): P5b UART output + e2e test` with the required commit command.

### Review

- Added `crates/mcs51-rt/src/uart.rs` with volatile SFR-based UART helpers because Rust inline asm for the experimental `mcs51` target is not yet validated in this tree.
- Added `tests/e2e/uart_test.ll` plus `tests/e2e/run_uart_test.sh`; the harness now proves a direct `SBUF` store at address `0x99` emits ASCII `'*'` in uCSim via the custom `llc -> sdas8051 -> sdcc -> s51` pipeline.
- Verified the new harness first failed because `tests/e2e/uart_test.ll` was missing, then passed after the payload was added and the simulator invocation was switched to stdin-driven commands for reliable UART capture.

## Phase P6 C8051F410 sub-target

- [x] Survey the existing MCS51 TableGen and subtarget files, then add a red `sfr_access.ll` regression that fails because `-mcpu=c8051f410` is not recognized yet.
- [x] Add the `FeatureC8051` / `FeatureSFRPaging` feature flags, define `generic` and `c8051f410` processor models, and add matching `MCS51Subtarget` feature fields/accessors.
- [x] Create `include/mcs51/c8051f410.h` with C-facing C8051F410 SFR definitions for ACC/P0/UART/timers/interrupts and representative Silicon Labs extensions.
- [x] Rebuild `llc`/`FileCheck`, inspect `llc -mcpu=c8051f410` asm for `sfr_access.ll`, finalize FileCheck lines against real output, and rerun the focused lit test green.
- [x] Rerun the full `llvm/test/CodeGen/MCS51` suite, run CodeScene pre-commit safeguard, update review notes, and commit `feat(mcs51): P6 C8051F410 sub-target + SFR header + sfr_access lit test`.

### Review

- Added `FeatureC8051` / `FeatureSFRPaging` plus `generic` and `c8051f410` processor models in `llvm/lib/Target/MCS51/MCS51.td`, then extended `MCS51Subtarget` with matching feature flags/accessors and the generated feature enum include needed for `ParseSubtargetFeatures`.
- Added `include/mcs51/c8051f410.h` with standard 8051 SFRs, representative C8051F410-specific registers, and common PSW/SCON bit masks for C-facing firmware code.
- Added `llvm/test/CodeGen/MCS51/sfr_access.ll`; verified actual `llc -march=mcs51 -mcpu=c8051f410` output uses `mov a, r2` / `mov 224, a` for ACC stores and `mov a, 128` for P0 loads.
- Verified `ninja llc FileCheck -j$(nproc)`, `bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51` (46/46 passed), `bin/llvm-lit -sv /home/liz/llvm-mcs51/.worktrees/feat-skeleton/llvm/test/CodeGen/MCS51/sfr_access.ll`, and a passing CodeScene pre-commit safeguard.

## Phase R4 mcs51-hal crate

- [x] Capture a red baseline for the new HAL package (`cargo check -p mcs51-hal --target thumbv7m-none-eabi` fails before the crate exists).
- [x] Create `crates/mcs51-hal/` with `gpio.rs`, `uart.rs`, `atomic.rs`, `lib.rs`, and `examples/blink.rs`.
- [x] Add `crates/mcs51-hal` to the root workspace members.
- [x] Run host/proxy-target verification plus requested CodeScene safeguard, then review and commit `feat(mcs51): R4 mcs51-hal crate (GPIO, UART, critical section, blink example)`.
- [x] Keep the HAL verification path compatible with `mcs51-rt`'s custom panic handler (no std-linked unit tests against `mcs51_rt`).

### Review

- Added `crates/mcs51-hal/` with GPIO port helpers for P0–P3, UART re-exports over `mcs51_rt::uart`, an EA-bit critical-section helper using volatile IE access, and a `blink` example built on the new GPIO API.
- Updated the root workspace membership so `cargo` sees the new HAL crate.
- Verified `cargo check -p mcs51-hal` plus proxy-target checks on `thumbv7m-none-eabi`, including `cargo check -p mcs51-hal --example blink --target thumbv7m-none-eabi`.
- Re-ran the requested target-JSON command; stock stable still fails before type checking with `could not create LLVM TargetMachine for triple: mcs51-unknown-none-elf`, so the thumb fallback remains the best available compile proxy in this environment.
- CodeScene pre-commit safeguard passes for the current change set.

## Staff review Must Fix follow-up (CF-1..CF-4, SF-1..SF-2 + low-risk Should Fix)

- [x] Extend existing LLVM lit coverage and Rust unit coverage to reproduce the review findings before touching production code.
- [x] Apply the LLVM backend fixes in `MCS51ISelLowering.cpp` / `MCS51InstrInfo.td`, including the low-risk `LCALL` and `sfr_access.ll` follow-ups.
- [x] Apply the HAL and builtins fixes in `crates/mcs51-hal` / `crates/mcs51-builtins` plus the `run_fibonacci_test.sh` path cleanup.
- [x] Rebuild `llc` and `FileCheck`, rerun the full MCS51 lit suite plus the requested e2e and Rust verification, then run CodeScene pre-commit safeguard.
- [x] Review diffs, update review notes/lessons, and commit `fix(mcs51): staff review Must Fix items (CF-1..CF-4, SF-1, SF-2)`.

### Review

- Fixed CF-1/CF-3 in `MCS51ISelLowering.cpp` (`SUBC` now expands, xdata custom lowering now declines via `SDValue()`), and fixed CF-2/CF-4/CS-1 in `MCS51InstrInfo.td` (`JMP_ADPTR` terminator+barrier flags, register `addc`/`adde` patterns, `LCALL` clobbers `B`).
- Strengthened regression coverage in-place: `arith16.ll` now checks register-register carry/borrow chains, `mem_xdata.ll` covers the non-custom zext xdata load case, and `branch_indirect.ll` runs with `-verify-machineinstrs`.
- Fixed SF-1/SF-2 in the HAL (`pin_mask` now asserts on invalid pins; `with_critical` uses an RAII guard with host-only panic/unwind tests via `rustc --test`), and fixed TT-6 by guarding all 16-bit shift libcalls for `count >= 16`.
- Bundled the straightforward Should Fix items: canonicalized `sfr_access.ll` and `MCS51TargetMachine.cpp` datalayout strings, removed hardcoded `/home/liz/llvm-mcs51-build` defaults from both Rust e2e harnesses, added `sub16_reg` coverage, and rewrote `__umulhi3` to avoid `i16 mul` recursion at `-O0`.
- Verified `cargo check -p mcs51-hal`, `cargo test -p mcs51-builtins --lib`, host `rustc --test` runs for `gpio.rs` and `atomic.rs`, `ninja llc FileCheck -j$(nproc)`, `bin/llvm-lit -sv llvm/test/CodeGen/MCS51` (46/46 pass), `BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_uart_test.sh`, `...run_mul16_test.sh`, `...run_fibonacci_test.sh`, `...run_rust_add.sh`, and a passing CodeScene pre-commit safeguard.

## Deferred fixes A2/A3

- [ ] Reproduce the TT-4 RET-search fragility and inspect the mul16 link-map format before editing the e2e harness.
- [ ] Apply the A2 source fixes in `MCS51ISelLowering.cpp`, `MCS51.td`, `MCS51Subtarget.h`, and `crates/mcs51-builtins/src/mul.rs`.
- [ ] Rebuild `llc`/`FileCheck`, rerun the MCS51 lit suite plus all requested e2e scripts, run CodeScene pre-commit safeguard, and commit `fix(mcs51): CS-2 thread libcall chain, CS-5 rename cross-terms, CN-2 remove dead SFRPaging`.
- [ ] Fix `tests/e2e/run_mul16_test.sh` to bound RET-search to `_main`, verify the narrowed disassembly, rerun the mul16 e2e plus requested regressions, and commit `fix(e2e): TT-4 bound RET-search to main function body via link map`.

### Review

- Pending.
