# `mcs51-rt`

`mcs51-rt` is a minimal bare-metal runtime crate for the experimental MCS-51 / 8051 LLVM backend prototype in this repository. It provides the intended BSP surface: a reset entry point, default interrupt-vector stubs, a tiny `entry!` macro, and a linker script describing the prototype C8051F410-style memory map.

## What this crate provides

- `entry!(main);` to export a Rust function as the runtime entry point.
- A 3-byte reset trampoline at `0x0000` plus `_start` at `0x0033`, immediately after the fixed interrupt-vector window.
- Default interrupt vector stubs for the classic 8051 vectors:
  - `0x0003` INT0
  - `0x000B` Timer0
  - `0x0013` INT1
  - `0x001B` Timer1
  - `0x0023` UART0
  - `0x002B` Timer2
- `link.x`, which captures the prototype flash / IDATA / XDATA layout for the C8051F410.

## Intended usage

```rust
#![no_std]
#![no_main]

use mcs51_rt::entry;

entry!(main);

fn main() -> ! {
    loop {}
}
```

The example in [`examples/blink.rs`](examples/blink.rs) shows the same pattern against a simple GPIO-like SFR toggle.

## Deliberate skeleton limitations

This crate is intentionally not a complete CRT or production BSP yet.

- `_start` currently jumps straight to `main` without setting the stack pointer, copying `.data`, or zeroing `.bss`.
- The interrupt handlers are placeholder functions that spin forever; if interrupts are enabled and one fires before a real handler is installed, the CPU will hang in that stub.
- The linker script reserves each 8-byte interrupt slot explicitly and asserts that no placeholder grows past its hardware vector window.

Those caveats are part of the crate contract for now: this is a layout/API PoC, not a firmware image you should flash as-is.

## Toolchain limitation: custom target is not accepted by stock `rustc`

The repository already contains `targets/mcs51-unknown-none-elf.json`, but stock `rustc` still rejects it because upstream rustc/LLVM does not yet register `arch = "mcs51"`. In this worktree, the requested probe is:

```bash
cargo +nightly build \
  --target ../../targets/mcs51-unknown-none-elf.json \
  -Z build-std=core
```

At the time this skeleton was added, that command fails with:

```text
error: could not create LLVM TargetMachine for triple: mcs51-unknown-none-elf: No available targets are compatible with triple "mcs51-unknown-none-elf"
```

So this crate is currently a structural PoC rather than a standard `cargo build` target.

## Manual LLVM IR workaround

Until rustc learns the target, the practical workaround is the same one documented in `rust-demo/README.md`:

1. Produce LLVM IR with a patched rustc, or fall back to hand-authored IR (`rust-demo/src/rust_add.manual.ll`).
2. Run the repository's custom backend, for example:
   `$LLVM_MCS51_BUILD/bin/llc -mtriple=mcs51-unknown-none-elf -filetype=asm ...`
3. Adapt the emitted assembly for the SDCC tools.
4. Assemble/link with `sdas8051`/`sdcc`.

This crate exists so that, once rustc target registration lands, a Rust-side runtime API already has a home.

## Linker script usage

`link.x` describes the expected placement for reset code, interrupt vectors, text, rodata, `.data`, and `.bss`.

A future fully integrated flow would pass it with something like:

```bash
cargo rustc -- -C link-arg=-Tlink.x
```

Today that is only illustrative. The standard Rust `ld.lld`-based flow does not produce the Intel HEX style image expected by the 8051 tools, and a real end-to-end image still needs the SDCC-side assembler/linker flow. The `.ihx` suffix in the target JSON is therefore just a filename convention today; it does not mean `cargo` emitted a real Intel HEX file.

## C8051F410 memory map

- Reset vector: `0x0000`
- Interrupt vectors: `0x0003`, `0x000B`, `0x0013`, `0x001B`, `0x0023`, `0x002B`
- `idata` window: `0x00..=0x7F`, with `0x00..=0x2F` reserved for register banks / bit-addressable RAM and `0x30..=0x7F` exposed to `.data` / `.bss` in this skeleton linker script
- `xdata`: `0x0000..=0x0FFF` (4 KiB internal XRAM window)
- Code flash: `0x0000..=0x7FFF` (32 KiB)
- Pointer width / `usize`: 16-bit (`usize = u16`)

## Verification

The crate layout itself was verified in this worktree with:

```bash
cargo check
cargo check --example blink
```

Both commands succeed on the host toolchain, which validates the Rust syntax, macro wiring, and example structure. They do not validate target-specific code generation. Only the custom-target build remains blocked on rustc target registration.

## Status

This is intentionally a skeleton crate for API and layout experiments. It is not yet a production-ready BSP and it does not by itself produce a runnable firmware image through the stock Rust toolchain.
