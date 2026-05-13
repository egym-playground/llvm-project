# Lessons

- FileCheck comments belong on separate comment lines: appending explanations to `; CHECK:` lines changes the literal match and can break the test.
- When changing instruction register uses or spill helpers in the LLVM backend, run `llc -verify-machineinstrs` on a focused regression: it exposes hidden live-in/liveness bugs that plain asm FileCheck can miss.
- Be careful with custom `ZERO_EXTEND` lowering on MCS51: generic `(i16 (zext R0/R1))` nodes are how idata `@r0/@r1` load/store patterns match, so zero-extend customizations must preserve those live-in cases.
- Cargo custom target JSON builds need `-Z json-target-spec`; after that, stock nightly still cannot compile MCS51 until Rust is linked against an LLVM that can create an `mcs51-unknown-none-elf` TargetMachine.
- On the ascending 8051 stack, any helper that saves a scratch register before reading a stacked argument must subtract one extra byte from the SP-relative offset or it will read the return address instead of the argument payload.
- For uCSim UART e2e tests, `s51 -g image.ihx -S out=...` was flaky about creating the serial-output file; piping `file "..."` / `run` commands on stdin made UART capture reliable.
- `mcs51-hal` depends on `mcs51-rt`'s custom panic handler, so `cargo test -p mcs51-hal` will hit duplicate `panic_impl`; use `cargo check` for the crate and `rustc --test` on individual modules for host-only unit coverage.
