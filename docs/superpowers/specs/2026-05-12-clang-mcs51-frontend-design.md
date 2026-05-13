# Design: Clang C Frontend → MCS51 Backend Integration

**Date:** 2026-05-12  
**Status:** Approved  
**Target:** Silicon Labs C8051F410 (MCS-51 / 8051 architecture)  
**Repository:** `/home/liz/llvm-upstream/llvm-project-mcs51`, branch `feat/mcs51-backend`

---

## Overview

Wire the Clang C frontend to the existing MCS51 LLVM backend so that:

```
clang -target mcs51-unknown-none-elf -mmcu=c8051f410 source.c -o out.ihx
```

produces a loadable Intel Hex file via the pipeline:

```
Clang (C17) → LLVM IR → llc -march=mcs51 → .asm → sdas8051 → .rel → sdld → .ihx
```

**Constraints:**
- SDCC-compatible ABI (same registers, same argument order — Clang output links against SDCC libraries)
- C17 as the default language standard
- Three-layer implementation: TargetInfo + ABI/CodeGen + Driver/ToolChain
- Upstream-quality code (correct Doxygen, LLVM conventions)
- Delivery as two ordered commits (Wave A: compiler; Wave B: driver)

**Reference implementation:** AVR Clang integration (`clang/lib/Basic/Targets/AVR.cpp`, `CodeGen/Targets/AVR.cpp`, `Driver/ToolChains/AVR.cpp`) — used as a starting point with AVR-specific constructs removed and replaced with MCS51 equivalents.

---

## AVR-isms Inventory

The following AVR-specific constructs exist in the reference files. Each is either removed or replaced for MCS51.

### TargetInfo (`Basic/Targets/AVR.cpp`, 498 lines)

| AVR construct | MCS51 action |
|---|---|
| `MCUInfo AVRMcus[]` — ~200 MCU entries | Replace with `MCUInfo MCS51Mcus[]` — single entry: `{"c8051f410", "__C8051F410__", 0x10000, 0x1100}` |
| `__flash`, `__flash1`…`__flash5`, `__memx` named address spaces | Remove; replace with `__code=1`, `__idata=2`, `__xdata=3`, `__pdata=4`, `__bit=5` |
| `__AVR_ARCH__` and `__AVR_ATmegaXXX__` predefined macros | Remove; replace with `__MCS51__=1` and `__C8051F410__=1` |
| `__builtin_avr_*` builtins (delay cycles, NOP, etc.) | Remove entirely |
| AVRTiny sub-architecture branches | Remove; MCS51 has one variant |
| `setjmp` buffer = 18 bytes (18 AVR callee-saved regs) | Replace with 3 bytes (2-byte PC + 1-byte SP) |

### CodeGen (`CodeGen/Targets/AVR.cpp`, 154 lines)

| AVR construct | MCS51 action |
|---|---|
| `ParamRegs`/`RetRegs` dynamic sizing (AVR vs AVRTiny) | Remove; fixed: 6 param regs (R2–R7), return in A or DPTR |
| `__flash*` address space diagnostics | Remove; replace with warning if `const` data is in `__xdata`/`__idata` instead of `__code` |
| `AVRInterruptAttr`/`AVRSignalAttr` function decoration | Remove; replace with `MCS51InterruptAttr` emitting `naked` + interrupt-number attribute |
| AVRTiny branch in `computeInfo` | Remove |

### Driver (`Driver/ToolChains/AVR.cpp`, 615 lines)

| AVR construct | MCS51 action |
|---|---|
| `MCUInfo` table with ~200 entries, `GetMCUFamilyName`, `GetMCUSectionAddressData` | Replace with single-entry table; remove family/section-address concepts |
| `avr-gcc`, `avr-ld`, `avrdude` invocations | Remove; replace with `llc`, `sdas8051`, `sdld` |
| avr-libc path detection (`/usr/lib/avr`, GCC multilib paths) | Remove; replace with SDCC path detection |
| GCC installation search for include/lib dirs | Replace with SDCC installation search |

---

## Layer 1: TargetInfo (`clang/lib/Basic/Targets/MCS51.h` + `MCS51.cpp`)

### Type model

Matches SDCC defaults and is C17-compliant (`int` ≥ 16 bits is valid):

| C type | Width | Align |
|--------|-------|-------|
| `char` | 8 | 8 |
| `short` | 16 | 8 |
| `int` | 16 | 8 |
| `long` | 32 | 8 |
| `long long` | 64 | 8 |
| pointer | 16 | 8 |
| `float` / `double` / `long double` | 32 | 8 (software IEEE 754 single) |

`CharIsSigned = false` — 8051 `char` is unsigned by default (SDCC convention).  
`HasFloat128 = false` — no FPU.

Data layout string (matches MCS51 backend): `e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8`

### Named address spaces

Standard 8051 memory model:

| C qualifier | Address space ID | Pointer width | Description |
|-------------|-----------------|---------------|-------------|
| `__code` | 1 | 16 | Program memory (ROM), read-only |
| `__idata` | 2 | 8 | Internal data RAM (direct + indirect, 256B) |
| `__xdata` | 3 | 16 | External data RAM (up to 64K) |
| `__pdata` | 4 | 8 | Paged external RAM (MOVX @Ri, 256B page) |
| `__bit` | 5 | 1 | Bit-addressable area |

`getPointerWidthV(LangAS AS)`:
- Returns 8 for `__idata`, `__pdata`, `__bit` (1-byte indirect addressing)
- Returns 16 for `__code`, `__xdata`, default

### Predefined macros

```
__MCS51__ = 1
__C8051F410__ = 1        (when -mmcu=c8051f410)
__MCS51_IRAM_SIZE__ = 0x100
__MCS51_XRAM_SIZE__ = 0x1000
__MCS51_CODE_SIZE__ = 0x10000
```

### MCU table

```cpp
struct MCUInfo {
  StringRef Name;    // -mmcu= value
  StringRef Define;  // __C8051F410__
  unsigned  FlashSize;
  unsigned  RAMSize;
};
static const MCUInfo MCS51Mcus[] = {
  {"c8051f410", "__C8051F410__", 0x10000, 0x1100},
};
```

Expandable to other Silicon Labs 8051 variants without design changes.

### setjmp buffer

`MaxSjLjFrameSize = 3` — 2 bytes PC (return address) + 1 byte SP snapshot.

### Interrupt attribute

`MCS51InterruptAttr` accepted at this layer; the vector number is validated (0–63 for C8051F410's 32-vector table). Malformed interrupt numbers produce a diagnostic.

---

## Layer 2: ABI/CodeGen (`clang/lib/CodeGen/Targets/MCS51.cpp`)

### `MCS51ABIInfo : DefaultABIInfo`

Mirrors `MCS51CallingConv.td` exactly:

**Return values:**
- `i1`, `i8` → direct (accumulator A); no zero-extension to i16
- `i16` → direct (DPTR: DPH:DPL)
- struct ≤ 2 bytes → direct
- struct > 2 bytes → indirect (hidden first arg pointer in R0)

**Arguments** (tracked via `usedRegs` counter in `computeInfo`):
- `i1`, `i8` → direct; consumes 1 register from {R2, R3, R4, R5, R6, R7}
- `i16` → direct via DPTR; only one i16 arg in registers (subsequent i16 args spill to stack)
- `__idata` pointer → R0 or R1 (indirect pointer registers); limit 2
- aggregate fitting remaining regs → direct
- anything else → indirect (passed by pointer on stack)

`computeInfo` processes args left-to-right, consuming register budget. Once budget exhausted, all remaining args go indirect.

**Interrupt functions (`MCS51InterruptAttr`):**
- Emit `naked` attribute (prologue/epilogue handled by backend ISR code)
- Emit `interrupt-number=N` LLVM function attribute
- Emit call-clobbered-all so the backend saves/restores all live regs

**`MCS51TargetCodeGenInfo`:**
- Wraps `MCS51ABIInfo`
- `checkFunctionCallABI`: warn if a `__code` pointer is passed where a `__xdata` pointer is expected (address space mismatch)

---

## Layer 3: Driver/ToolChain (`clang/lib/Driver/ToolChains/MCS51.h` + `MCS51.cpp`)

### `MCS51ToolChain : ToolChain`

Handles `clang -target mcs51-unknown-none-elf -mmcu=c8051f410 source.c -o out.ihx`.

### Pipeline

```
Clang    → LLVM IR         (via normal Clang codegen path)
llc      → output.asm      (MCS51 backend; found on PATH or via -mllc=<path>)
sdas8051 → output.rel      (SDCC relocatable)
sdld     → output.ihx      (Intel Hex; SDCC linker)
```

### SDCC installation discovery (in order)

1. `$SDCC_HOME` environment variable
2. `which sdcc` parent directory
3. `/usr/local/share/sdcc`
4. `/usr/share/sdcc`

If SDCC is not found, emit a diagnostic: `"SDCC installation not found; install SDCC or set SDCC_HOME"`.

### Include paths (automatically added)

```
$(SDCC_HOME)/include/mcs51
$(SDCC_HOME)/include
```

### Library paths (automatically added for linking)

```
$(SDCC_HOME)/lib/small       # small memory model (idata pointers default)
```

### Driver flags

| Flag | Effect |
|------|--------|
| `-mmcu=c8051f410` | Select MCU; sets flash/RAM sizes, predefined macros |
| `-mllc=<path>` | Override `llc` binary location (default: `llc` on PATH) |
| `-msdcc=<path>` | Override SDCC root directory |
| `--model-small` | (default) SDCC small memory model |
| `--model-large` | SDCC large memory model |

### `sdas8051` invocation

```
sdas8051 -plo <output.rel> <input.asm>
```

### `sdld` invocation

```
sdld -m -w -c --out-fmt-ihx -b CSEG=0x0000 -b DSEG=0x0030 \
     $(SDCC_HOME)/lib/small/mcs51.lib \
     <input.rel> -o <output.ihx>
```

Segment addresses are fixed for C8051F410 (`CSEG` at code start 0x0000, `DSEG` at data start 0x0030 per SDCC convention).

### MCU table

```cpp
struct MCUInfo {
  StringRef Name;
  unsigned  FlashSize;
  unsigned  RAMSize;
};
static const MCUInfo MCS51Mcus[] = {
  {"c8051f410", 0x10000, 0x1100},
};
```

---

## Registration Points

### Wave A commit (compiler only)

| File | Change |
|------|--------|
| `clang/lib/Basic/Targets/MCS51.h` | New: `MCS51TargetInfo` declaration |
| `clang/lib/Basic/Targets/MCS51.cpp` | New: `MCS51TargetInfo` implementation |
| `clang/lib/Basic/Targets/CMakeLists.txt` | Add `MCS51.cpp` |
| `clang/lib/Basic/Targets.cpp` | Add `case Triple::mcs51:` in arch switch |
| `clang/lib/CodeGen/Targets/MCS51.cpp` | New: `MCS51ABIInfo` + `MCS51TargetCodeGenInfo` |
| `clang/lib/CodeGen/TargetInfo.cpp` (or .h) | Register `createMCS51TargetCodeGenInfo` |
| `clang/lib/CodeGen/CMakeLists.txt` | Add `Targets/MCS51.cpp` |
| `clang/test/CodeGen/mcs51-abi.c` | New: ABI lowering FileCheck tests |

### Wave B commit (driver)

| File | Change |
|------|--------|
| `clang/lib/Driver/ToolChains/MCS51.h` | New: `MCS51ToolChain` declaration |
| `clang/lib/Driver/ToolChains/MCS51.cpp` | New: `MCS51ToolChain` implementation |
| `clang/lib/Driver/CMakeLists.txt` | Add `ToolChains/MCS51.cpp` |
| `clang/lib/Driver/Driver.cpp` | Add `case Triple::mcs51:` in TC selection |
| `clang/test/Driver/mcs51-toolchain.c` | New: driver invocation FileCheck tests |

---

## Test Plan

### Continuous ucSim Validation

Every non-trivial implementation step must be validated by running a real C program through the full pipeline and executing it under ucSim (the MCS51 software simulator). This catches ABI mismatches, codegen regressions, and linker errors that FileCheck alone cannot detect.

Reference program for smoke-testing:

```c
// test.c
int add(int a, int b) { return a + b; }
int main(void) { return add(21, 21); }   // exit code 42 expected
```

Pipeline:

```bash
clang -target mcs51-unknown-none-elf -mmcu=c8051f410 -O1 test.c -o test.ihx
s51 -t C8051F410 test.ihx          # ucSim; check exit value == 42
```

This ucSim smoke test is run after every Wave A step (ABI/codegen changes) and every Wave B step (driver/pipeline changes). Any failure blocks the next step.

### Wave A tests (`clang/test/CodeGen/mcs51-abi.c`)

Verify ABI lowering via FileCheck on emitted LLVM IR:

- i8 return → direct (no extension)
- i16 return → direct DPTR
- 6 i8 args → 6 direct args (fit in R2–R7)
- 7th i8 arg → indirect (spills to stack)
- struct ≤2 bytes → direct return
- struct > 2 bytes → indirect (sret)
- `__interrupt(0)` function → `naked` attribute + `interrupt-number=0`

### Wave B tests (`clang/test/Driver/mcs51-toolchain.c`)

Verify driver flag emission via `-###` (dry-run mode):

- `llc` invoked with `-march=mcs51`
- `sdas8051 -plo` invoked for assembly step
- `sdld` invoked with correct segment addresses
- SDCC include path appears in `-cc1` invocation
- `-mmcu=c8051f410` sets `__C8051F410__` preprocessor define

---

## File Size Estimates

| File | Est. lines | Reference |
|------|-----------|-----------|
| `Basic/Targets/MCS51.h` | ~50 | AVR.h = 60 |
| `Basic/Targets/MCS51.cpp` | ~200 | AVR.cpp = 498 (halved by removing MCU table) |
| `CodeGen/Targets/MCS51.cpp` | ~120 | AVR CodeGen = 154 |
| `Driver/ToolChains/MCS51.h` | ~40 | AVR = implicit |
| `Driver/ToolChains/MCS51.cpp` | ~300 | AVR = 615 (halved by removing MCU table + avr-libc) |
| Registration changes | ~30 | |
| **Total** | **~740** | AVR total = 1267 |

---

## Open Questions / Deferred

1. **`__bit` address space**: The 8051 bit-addressable area is unusual (1-bit wide, byte-addressed in SFR space). Clang's address space model may need a custom `getPointerWidthV` override. If this causes issues, `__bit` can be deferred to a follow-on commit.

2. **Named address space pointer arithmetic**: SDCC allows `__xdata char *p = (__xdata char *)0x1000`. The Clang address space cast semantics need to be verified against LLVM's `addrspacecast` instruction. Punt to testing phase.

3. **Multiple MCU variants**: The table starts with one entry. Adding more Silicon Labs 8051 variants (C8051F38x, C8051F02x, etc.) is a pure data change in the MCU table — no design change.

4. **C++ support**: Clang will accept `--language=c++` against this target. The ABI may not handle C++ name mangling or vtable layout correctly. Scope limited to C17 for now.
