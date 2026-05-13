# Rust integration PoC for MCS51

This directory captures the Rust proof-of-concept for the custom MCS51 LLVM backend.

## Target JSON

`targets/mcs51-unknown-none-elf.json` defines the custom Rust target:

- `arch: "mcs51"` — requests an MCS51-flavoured target from rustc.
- `llvm-target: "mcs51-unknown-none-elf"` — matches the custom LLVM backend triple.
- `data-layout` — mirrors the backend data layout, including 16-bit pointers and 8-bit integer alignment.
- `target-pointer-width: 16` — makes `usize = u16`.
- `target-c-int-width: 16` — matches the ABI choice used by SDCC-style small-model targets.
- `atomic-cas: false` / `max-atomic-width: 8` — reflects the absence of native wide atomics.
- `panic-strategy: "abort"` — required because unwinding is not implemented.
- `relocation-model: "static"`, `linker-flavor: "ld.lld"`, `exe-suffix: ".ihx"`, `eh-frame-header: false` — keep the prototype freestanding and bare-metal oriented.

## Why `usize = u16`

MCS51 is an 8-bit CPU, but DPTR is a genuine 16-bit pointer register. That makes the AVR-style model architecturally honest:

- pointers are 16-bit,
- `usize` is therefore `u16`,
- `int` is also modelled as 16-bit for the target ABI.

This is the same fundamental choice the AVR Rust target makes, not a fake compatibility hack.

## Pipeline

The end-to-end path exercised by `tests/e2e/run_rust_add.sh` is:

1. `rustc +nightly --emit=llvm-ir` using `targets/mcs51-unknown-none-elf.json`
2. `/home/liz/llvm-mcs51-build/bin/llc -mtriple=mcs51-unknown-none-elf -filetype=asm`
3. adapt the LLVM assembly into SDCC/SDAS 8051 syntax (`.module`, `.area`, underscore-prefixed globals)
4. `sdas8051` assembles the Rust object and a tiny `_main` harness
5. `sdcc --model-small` links the `.rel` files into `.ihx`
6. `s51 -t 8051` runs the image and verifies `ACC = 42`

The harness calls `_rust_add(21, 21)`, so success means the Rust-generated function returned 42 all the way through the custom backend.

## Current limitations

The frontend step is still experimental:

- today, `rustc +nightly --target targets/mcs51-unknown-none-elf.json` fails with `No available targets are compatible with triple "mcs51-unknown-none-elf"`, which means rustc's bundled LLVM does not yet know about the custom MCS51 backend;
- even after that is fixed, a full `#[no_std]` flow will still need `build-std`/`libcore` support for this target;
- until those gaps are closed, `rust-demo/src/rust_add.manual.ll` is the fallback IR used by the e2e script.

The fallback keeps the backend proof moving while documenting the exact upstream work still needed.

## Manual run

From the repository root:

```bash
BUILD_DIR=/home/liz/llvm-mcs51-build bash tests/e2e/run_rust_add.sh
```

Useful standalone probes:

```bash
rustc +nightly --edition 2021 \
  --target targets/mcs51-unknown-none-elf.json \
  --emit=llvm-ir \
  -C panic=abort \
  -C opt-level=1 \
  --crate-type=lib \
  rust-demo/src/lib.rs \
  -o build/e2e-rust-add/rust_add.ll

/home/liz/llvm-mcs51-build/bin/llc \
  -mtriple=mcs51-unknown-none-elf \
  -filetype=asm \
  build/e2e-rust-add/rust_add.ll \
  -o build/e2e-rust-add/rust_add.raw.s
```

If the first command fails, copy `rust-demo/src/rust_add.manual.ll` into `build/e2e-rust-add/rust_add.ll` and continue with the backend half of the pipeline.

## Next steps

1. Register the MCS51 architecture in rustc so custom targets stop failing at `arch = "mcs51"`.
2. Add `build-std=core` support so `core` is built automatically for this target.
3. Grow the demo from one function into a tiny runtime crate plus startup glue.
4. Replace the hand-written `_main` harness with Rust-side entry support once the runtime exists.
