# Clang C Frontend → MCS51 Backend Integration Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wire the Clang C17 frontend to the existing MCS51 LLVM backend so that `clang -target mcs51-unknown-none-elf -mmcu=c8051f410 source.c -o out.ihx` produces a loadable Intel Hex file validated by ucSim.

**Architecture:** AVR's Clang integration is used as the starting template; all AVR-specific constructs are identified and replaced with MCS51 equivalents. Delivered in two commits: Wave A (TargetInfo + ABI/CodeGen — enables `clang -emit-llvm`) and Wave B (Driver/ToolChain — enables full `source.c → .ihx` pipeline). ucSim validation (`s51 -t 8051`) runs after both waves.

**Tech Stack:** C++17, LLVM 19 Clang infrastructure, sdas8051 assembler, sdld linker, s51 simulator (ucSim)

**Source tree:** `/home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/`
**Build dir:** `/home/liz/llvm-mcs51-build/` (already configured with `LLVM_ENABLE_PROJECTS=clang`)
**Build command:** `cd /home/liz/llvm-mcs51-build && ninja clang -j$(nproc)`

---

## File Map

| File | Action | Responsibility |
|------|--------|----------------|
| `clang/lib/Basic/Targets/MCS51.h` | Create | `MCS51TargetInfo` class declaration |
| `clang/lib/Basic/Targets/MCS51.cpp` | Create | Type model, predefined macros, MCU table |
| `clang/lib/Basic/CMakeLists.txt` | Modify | Register `Targets/MCS51.cpp` |
| `clang/lib/Basic/Targets.cpp` | Modify | Include MCS51.h, add `case Triple::mcs51:` |
| `clang/lib/CodeGen/Targets/MCS51.cpp` | Create | SDCC-compatible ABI lowering |
| `clang/lib/CodeGen/TargetInfo.h` | Modify | Declare `createMCS51TargetCodeGenInfo` |
| `clang/lib/CodeGen/CodeGenModule.cpp` | Modify | Add `case Triple::mcs51:` dispatch |
| `clang/lib/CodeGen/CMakeLists.txt` | Modify | Register `Targets/MCS51.cpp` |
| `clang/test/CodeGen/mcs51-abi.c` | Create | FileCheck ABI lowering tests |
| `clang/lib/Driver/ToolChains/MCS51.h` | Create | `MCS51ToolChain`, `Assembler`, `Linker` declarations |
| `clang/lib/Driver/ToolChains/MCS51.cpp` | Create | SDCC discovery, sdas8051+sdld invocation |
| `clang/lib/Driver/CMakeLists.txt` | Modify | Register `ToolChains/MCS51.cpp` |
| `clang/lib/Driver/Driver.cpp` | Modify | Include MCS51.h, add `case Triple::mcs51:` |
| `clang/test/Driver/mcs51-toolchain.c` | Create | FileCheck driver dry-run tests |

---

## ucSim Smoke Script

Save this as `/tmp/mcs51_smoke.c` before starting — it is the validation program for every wave boundary:

```c
/* smoke test: add(21, 21) should return 42 */
int add(int a, int b) { return a + b; }
int main(void) { return add(21, 21); }
```

---

## Task 0: Baseline Build Check

**Files:** (none created)

- [ ] **Step 1: Build clang**

```bash
cd /home/liz/llvm-mcs51-build && ninja clang -j$(nproc) 2>&1 | tail -5
```

Expected: `[100%] Linking CXX executable bin/clang` (or `build of 'clang' succeeded`)

- [ ] **Step 2: Confirm MCS51 target is unknown**

```bash
/home/liz/llvm-mcs51-build/bin/clang -target mcs51-unknown-none-elf \
    -x c /dev/null -### 2>&1 | grep -i "unknown\|error" | head -3
```

Expected: error about `unknown target` or `unable to create target` — this is correct; it means the baseline is clean before our changes.

---

## Task 1: Write ABI FileCheck Tests (TDD — Wave A)

**Files:**
- Create: `clang/test/CodeGen/mcs51-abi.c`

- [ ] **Step 1: Create the test file**

```bash
cat > /home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/test/CodeGen/mcs51-abi.c << 'EOF'
// RUN: %clang_cc1 -triple mcs51-unknown-none-elf -emit-llvm -o - %s | FileCheck %s

// i8 return: must NOT be extended to i16.
// CHECK-LABEL: define{{.*}} i8 @ret_i8()
// CHECK: ret i8
char ret_i8(void) { return 42; }

// i16 return: direct.
// CHECK-LABEL: define{{.*}} i16 @ret_i16()
// CHECK: ret i16
int ret_i16(void) { return 42; }

// Six i8 args fit in R2-R7 → direct.
// CHECK-LABEL: define{{.*}} i8 @six_args(i8{{.*}}, i8{{.*}}, i8{{.*}}, i8{{.*}}, i8{{.*}}, i8{{.*}})
char six_args(char a, char b, char c, char d, char e, char f) {
    return a + b + c + d + e + f;
}

// i16 arg direct.
// CHECK-LABEL: define{{.*}} i16 @takes_int(i16{{.*}})
int takes_int(int x) { return x + 1; }

// Small struct (≤ 2 bytes) returned directly.
// CHECK-LABEL: define{{.*}} i16 @ret_small_struct()
// CHECK-NOT: sret
struct Small { char x; char y; };
struct Small ret_small_struct(void) {
    struct Small s = {1, 2};
    return s;
}

// Large struct (> 2 bytes) returned via sret pointer.
// CHECK-LABEL: define{{.*}} void @ret_large_struct(ptr{{.*}} sret
struct Large { char x[4]; };
struct Large ret_large_struct(void) {
    struct Large s = {{1, 2, 3, 4}};
    return s;
}

// Unsigned char — MCS51 char is unsigned by default.
// CHECK: @__CHAR_UNSIGNED__ = 1
// (This is a preprocessor define; verified separately via -dM)
EOF
```

- [ ] **Step 2: Verify test fails (target not yet known)**

```bash
cd /home/liz/llvm-mcs51-build && \
  bin/llvm-lit -sv \
  /home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/test/CodeGen/mcs51-abi.c \
  2>&1 | tail -10
```

Expected: FAIL with `error: unknown target triple` — confirms TDD baseline.

---

## Task 2: TargetInfo Header (`MCS51.h`)

**Files:**
- Create: `clang/lib/Basic/Targets/MCS51.h`

- [ ] **Step 1: Create the header**

```cpp
// File: clang/lib/Basic/Targets/MCS51.h
//===--- MCS51.h - Declare MCS-51 target feature support -------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// Declares the MCS-51 (8051) TargetInfo object.
///
//===----------------------------------------------------------------------===//

#ifndef LLVM_CLANG_LIB_BASIC_TARGETS_MCS51_H
#define LLVM_CLANG_LIB_BASIC_TARGETS_MCS51_H

#include "clang/Basic/TargetInfo.h"
#include "clang/Basic/TargetOptions.h"
#include "llvm/Support/Compiler.h"
#include "llvm/TargetParser/Triple.h"

namespace clang {
namespace targets {

/// Information about the MCS-51 (8051) target.
class LLVM_LIBRARY_VISIBILITY MCS51TargetInfo : public TargetInfo {
public:
  MCS51TargetInfo(const llvm::Triple &Triple, const TargetOptions &Opts);

  void getTargetDefines(const LangOptions &Opts,
                        MacroBuilder &Builder) const override;

  ArrayRef<Builtin::Info> getTargetBuiltins() const override {
    return std::nullopt;
  }

  BuiltinVaListKind getBuiltinVaListKind() const override {
    return TargetInfo::VoidPtrBuiltinVaList;
  }

  std::string_view getClobbers() const override { return ""; }

  ArrayRef<const char *> getGCCRegNames() const override;

  ArrayRef<TargetInfo::GCCRegAlias> getGCCRegAliases() const override {
    return std::nullopt;
  }

  bool validateAsmConstraint(const char *&Name,
                             TargetInfo::ConstraintInfo &Info) const override {
    return false;
  }

  /// MCS51 prefers \c int for 16-bit integers (same width, better codegen).
  IntType getIntTypeByWidth(unsigned BitWidth, bool IsSigned) const final {
    return BitWidth == 16 ? (IsSigned ? SignedInt : UnsignedInt)
                          : TargetInfo::getIntTypeByWidth(BitWidth, IsSigned);
  }

  IntType getLeastIntTypeByWidth(unsigned BitWidth,
                                 bool IsSigned) const final {
    return BitWidth == 16
               ? (IsSigned ? SignedInt : UnsignedInt)
               : TargetInfo::getLeastIntTypeByWidth(BitWidth, IsSigned);
  }

  bool isValidCPUName(StringRef Name) const override;
  void fillValidCPUList(SmallVectorImpl<StringRef> &Values) const override;
  bool setCPU(const std::string &Name) override;

  std::pair<unsigned, unsigned> hardwareInterferenceSizes() const override {
    return {8, 8};
  }

protected:
  std::string CPU; ///< Active MCU name (from -mmcu=).
};

} // namespace targets
} // namespace clang

#endif // LLVM_CLANG_LIB_BASIC_TARGETS_MCS51_H
```

---

## Task 3: TargetInfo Implementation (`MCS51.cpp`)

**Files:**
- Create: `clang/lib/Basic/Targets/MCS51.cpp`

- [ ] **Step 1: Create the implementation**

```cpp
// File: clang/lib/Basic/Targets/MCS51.cpp
//===--- MCS51.cpp - Implement MCS-51 target feature support ---------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// Implements the MCS-51 (8051) TargetInfo object.
///
//===----------------------------------------------------------------------===//

#include "MCS51.h"
#include "clang/Basic/MacroBuilder.h"
#include "llvm/ADT/StringSwitch.h"
#include "llvm/Support/Twine.h"

using namespace clang;
using namespace clang::targets;

namespace {

/// Describes a supported MCU variant.
struct MCUInfo {
  StringRef Name;      ///< Accepted by -mmcu=.
  StringRef Define;    ///< Predefined macro (e.g. __C8051F410__).
  unsigned FlashSize;  ///< Code flash size in bytes.
  unsigned RAMSize;    ///< Total addressable RAM in bytes.
};

} // namespace

/// Supported MCS-51 MCU variants.  Expand as new Silicon Labs devices are
/// validated.
static constexpr MCUInfo MCS51Mcus[] = {
    {"c8051f410", "__C8051F410__", 0x10000, 0x1100},
};

MCS51TargetInfo::MCS51TargetInfo(const llvm::Triple &Triple,
                                 const TargetOptions &Opts)
    : TargetInfo(Triple) {
  // --- Fundamental type model (SDCC-compatible, C17-compliant) ---
  TLSSupported = false;
  PointerWidth = 16;
  PointerAlign = 8;
  IntWidth = 16;   // C17 allows int >= 16 bits.
  IntAlign = 8;
  LongWidth = 32;
  LongAlign = 8;
  LongLongWidth = 64;
  LongLongAlign = 8;
  SuitableAlign = 8;
  DefaultAlignForAttributeAligned = 8;

  // No hardware FPU: all floating-point is software IEEE 754 single.
  HalfWidth = 16;
  HalfAlign = 8;
  FloatWidth = 32;
  FloatAlign = 8;
  DoubleWidth = 32;
  DoubleAlign = 8;
  DoubleFormat = &llvm::APFloat::IEEEsingle();
  LongDoubleWidth = 32;
  LongDoubleAlign = 8;
  LongDoubleFormat = &llvm::APFloat::IEEEsingle();

  // --- Integer type mappings ---
  SizeType = UnsignedInt;
  PtrDiffType = SignedInt;
  IntPtrType = SignedInt;
  Char16Type = UnsignedInt;
  WIntType = SignedInt;
  Int16Type = SignedInt;
  Char32Type = UnsignedLong;
  SigAtomicType = SignedChar;

  // SDCC convention: char is unsigned by default.
  CharIsSigned = false;

  // Data layout matches MCS51ISelLowering.cpp:
  //   little-endian, ELF mangling, 16-bit pointer, all 8-bit aligned.
  resetDataLayout(
      "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8");

  if (!Opts.CPU.empty())
    CPU = Opts.CPU;
}

void MCS51TargetInfo::getTargetDefines(const LangOptions &Opts,
                                       MacroBuilder &Builder) const {
  Builder.defineMacro("__MCS51__");

  for (const MCUInfo &MCU : MCS51Mcus) {
    if (MCU.Name == CPU) {
      Builder.defineMacro(MCU.Define);
      Builder.defineMacro("__MCS51_FLASH_SIZE__",
                          llvm::Twine(MCU.FlashSize).str());
      Builder.defineMacro("__MCS51_RAM_SIZE__",
                          llvm::Twine(MCU.RAMSize).str());
      break;
    }
  }

  // Standard 8051 internal memory layout (always emitted).
  Builder.defineMacro("__MCS51_IRAM_SIZE__", "0x100");
  Builder.defineMacro("__MCS51_XRAM_SIZE__", "0x1000");
  Builder.defineMacro("__MCS51_CODE_SIZE__", "0x10000");
}

ArrayRef<const char *> MCS51TargetInfo::getGCCRegNames() const {
  static const char *const GCCRegNames[] = {
      "A", "B", "R0", "R1", "R2", "R3", "R4", "R5", "R6", "R7",
      "DPTR", "DPL", "DPH", "SP",
  };
  return llvm::ArrayRef(GCCRegNames);
}

bool MCS51TargetInfo::isValidCPUName(StringRef Name) const {
  return llvm::any_of(MCS51Mcus,
                      [&](const MCUInfo &M) { return M.Name == Name; });
}

void MCS51TargetInfo::fillValidCPUList(
    SmallVectorImpl<StringRef> &Values) const {
  for (const MCUInfo &MCU : MCS51Mcus)
    Values.push_back(MCU.Name);
}

bool MCS51TargetInfo::setCPU(const std::string &Name) {
  if (!isValidCPUName(Name))
    return false;
  CPU = Name;
  return true;
}
```

---

## Task 4: Register TargetInfo (CMakeLists + Targets.cpp)

**Files:**
- Modify: `clang/lib/Basic/CMakeLists.txt:99`
- Modify: `clang/lib/Basic/Targets.cpp:20` and `:261`

- [ ] **Step 1: Add MCS51.cpp to Basic CMakeLists**

In `clang/lib/Basic/CMakeLists.txt`, after line 99 (`Targets/AVR.cpp`), add:

```
  Targets/MCS51.cpp
```

- [ ] **Step 2: Add include to Targets.cpp**

In `clang/lib/Basic/Targets.cpp`, after line 20 (`#include "Targets/AVR.h"`), add:

```cpp
#include "Targets/MCS51.h"
```

- [ ] **Step 3: Add case to Targets.cpp arch switch**

In `clang/lib/Basic/Targets.cpp`, find the block containing `case llvm::Triple::avr:` (around line 260). Add the following case immediately after the closing brace of the `avr` case:

```cpp
  case llvm::Triple::mcs51:
    return std::make_unique<MCS51TargetInfo>(Triple, Opts);
```

- [ ] **Step 4: Build and verify target is recognised**

```bash
cd /home/liz/llvm-mcs51-build && ninja clang -j$(nproc) 2>&1 | tail -5
```

Expected: build succeeds.

```bash
/home/liz/llvm-mcs51-build/bin/clang -target mcs51-unknown-none-elf \
    -x c /dev/null -### 2>&1 | head -5
```

Expected: No "unknown target" error; clang prints driver invocation lines.

```bash
/home/liz/llvm-mcs51-build/bin/clang -target mcs51-unknown-none-elf \
    -dM -E - < /dev/null 2>&1 | grep MCS51
```

Expected output:
```
#define __MCS51__ 1
#define __MCS51_IRAM_SIZE__ 0x100
#define __MCS51_XRAM_SIZE__ 0x1000
#define __MCS51_CODE_SIZE__ 0x10000
```

---

## Task 5: ABI/CodeGen (`clang/lib/CodeGen/Targets/MCS51.cpp`)

**Files:**
- Create: `clang/lib/CodeGen/Targets/MCS51.cpp`
- Modify: `clang/lib/CodeGen/TargetInfo.h:472`
- Modify: `clang/lib/CodeGen/CodeGenModule.cpp:133`
- Modify: `clang/lib/CodeGen/CMakeLists.txt:122`

- [ ] **Step 1: Create MCS51 ABI implementation**

```cpp
// File: clang/lib/CodeGen/Targets/MCS51.cpp
//===- MCS51.cpp ----------------------------------------------------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// MCS-51 (8051) ABI implementation — SDCC-compatible calling convention.
///
/// Calling convention (matches MCS51CallingConv.td):
///   Arguments: up to 6 i8 slots in R2-R7; i16 uses DPTR (1 slot of 2 bytes).
///   Return:    i8 in A; i16 in DPTR; sret pointer for larger aggregates.
///   Variadic:  all arguments on stack.
///
//===----------------------------------------------------------------------===//

#include "ABIInfoImpl.h"
#include "TargetInfo.h"

using namespace clang;
using namespace clang::CodeGen;

namespace {

class MCS51ABIInfo : public DefaultABIInfo {
  /// i8-equivalent register slots available for arguments (R2-R7 = 6 bytes).
  static constexpr unsigned ParamRegs = 6;
  /// i8-equivalent register slots available for the return value (A + DPTR
  /// = 2 bytes max).
  static constexpr unsigned RetRegs = 2;

public:
  using DefaultABIInfo::DefaultABIInfo;

  ABIArgInfo classifyReturnType(QualType Ty, bool &LargeRet) const {
    uint64_t TySize = getContext().getTypeSize(Ty);

    // Aggregate ≤ 2 bytes: returned directly in A / DPTR.
    if (isAggregateTypeForABI(Ty) && TySize <= RetRegs * 8)
      return ABIArgInfo::getDirect();

    // Aggregate > 2 bytes: hidden sret pointer passed in R0.
    if (isAggregateTypeForABI(Ty) && TySize > RetRegs * 8) {
      LargeRet = true;
      return getNaturalAlignIndirect(Ty);
    }

    // i8 scalars must NOT be sign/zero-extended to i16: MCS51 accumulator
    // is 8 bits.
    if (Ty->isIntegralOrEnumerationType() && TySize <= 8)
      return ABIArgInfo::getDirect();

    return DefaultABIInfo::classifyReturnType(Ty);
  }

  ABIArgInfo classifyArgumentType(QualType Ty, unsigned &NumRegs) const {
    uint64_t TySize = getContext().getTypeSize(Ty);

    // i8 occupies 2 register slots (SDCC pads to 16-bit on stack boundary).
    if (TySize == 8 && NumRegs >= 2) {
      NumRegs -= 2;
      return ABIArgInfo::getDirect();
    }

    // Round up to next even byte boundary.
    uint64_t AlignedSize = llvm::alignTo(TySize, 16);

    // Any type (including aggregates) that fits in remaining registers passes
    // directly.  This matches SDCC's "registers or memory, never split" rule.
    if (AlignedSize <= NumRegs * 8) {
      NumRegs -= AlignedSize / 8;
      return ABIArgInfo::getDirect();
    }

    // Registers exhausted — pass directly (spills to stack, matching SDCC).
    NumRegs = 0;
    return ABIArgInfo::getDirect();
  }

  void computeInfo(CGFunctionInfo &FI) const override {
    bool LargeRet = false;
    if (!getCXXABI().classifyReturnType(FI))
      FI.getReturnInfo() = classifyReturnType(FI.getReturnType(), LargeRet);

    // Variadic functions pass all arguments on the stack (no register args).
    unsigned NumRegs = FI.isVariadic() ? 0 : ParamRegs;

    // A large-struct return consumes the R0:R1 pointer slot (2 bytes).
    if (LargeRet)
      NumRegs = NumRegs > 2 ? NumRegs - 2 : 0;

    for (auto &I : FI.arguments())
      I.info = classifyArgumentType(I.type, NumRegs);
  }
};

class MCS51TargetCodeGenInfo : public TargetCodeGenInfo {
public:
  MCS51TargetCodeGenInfo(CodeGenTypes &CGT)
      : TargetCodeGenInfo(std::make_unique<MCS51ABIInfo>(CGT)) {}

  // Interrupt function attributes are a follow-on task (requires Attr.td
  // entry for MCS51InterruptAttr).
};

} // namespace

std::unique_ptr<TargetCodeGenInfo>
CodeGen::createMCS51TargetCodeGenInfo(CodeGenModule &CGM) {
  return std::make_unique<MCS51TargetCodeGenInfo>(CGM.getTypes());
}
```

- [ ] **Step 2: Declare createMCS51TargetCodeGenInfo in TargetInfo.h**

In `clang/lib/CodeGen/TargetInfo.h`, after line 472 (`createAVRTargetCodeGenInfo` declaration), add:

```cpp
std::unique_ptr<TargetCodeGenInfo>
createMCS51TargetCodeGenInfo(CodeGenModule &CGM);
```

- [ ] **Step 3: Dispatch in CodeGenModule.cpp**

In `clang/lib/CodeGen/CodeGenModule.cpp`, after the closing `}` of the `case llvm::Triple::avr:` block (around line 140), add:

```cpp
  case llvm::Triple::mcs51:
    return createMCS51TargetCodeGenInfo(CGM);
```

- [ ] **Step 4: Add MCS51.cpp to CodeGen CMakeLists**

In `clang/lib/CodeGen/CMakeLists.txt`, after line 122 (`Targets/AVR.cpp`), add:

```
  Targets/MCS51.cpp
```

- [ ] **Step 5: Build**

```bash
cd /home/liz/llvm-mcs51-build && ninja clang -j$(nproc) 2>&1 | tail -5
```

Expected: build succeeds with no new errors.

- [ ] **Step 6: Run ABI FileCheck test**

```bash
cd /home/liz/llvm-mcs51-build && \
  bin/llvm-lit -sv \
  /home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/test/CodeGen/mcs51-abi.c
```

Expected: PASS for all checks.

If any check fails, inspect the actual IR:

```bash
/home/liz/llvm-mcs51-build/bin/clang -cc1 \
    -triple mcs51-unknown-none-elf -emit-llvm -o - \
    /home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/test/CodeGen/mcs51-abi.c
```

---

## Task 6: Wave A ucSim Smoke Test

Validate the full C → IR → asm → rel → ihx → s51 pipeline manually (before the driver wires it automatically).

- [ ] **Step 1: Compile C to LLVM IR**

```bash
/home/liz/llvm-mcs51-build/bin/clang \
    -target mcs51-unknown-none-elf \
    -O1 -S -emit-llvm \
    /tmp/mcs51_smoke.c -o /tmp/mcs51_smoke.ll
```

Expected: `/tmp/mcs51_smoke.ll` created; first line contains `target triple = "mcs51-unknown-none-elf"`.

- [ ] **Step 2: Compile IR to assembly with MCS51 backend**

```bash
/home/liz/llvm-mcs51-build/bin/llc \
    -mtriple=mcs51-unknown-none-elf \
    /tmp/mcs51_smoke.ll -o /tmp/mcs51_smoke.asm
```

Expected: `/tmp/mcs51_smoke.asm` created. Spot-check: `grep "MOV\|RET\|CALL" /tmp/mcs51_smoke.asm | head -10`

- [ ] **Step 3: Assemble to relocatable**

```bash
sdas8051 -plo /tmp/mcs51_smoke.rel /tmp/mcs51_smoke.asm
```

Expected: `/tmp/mcs51_smoke.rel` created (no error output).

- [ ] **Step 4: Link to Intel Hex**

```bash
sdld -m -w -c --out-fmt-ihx \
    -b CSEG=0x0000 -b DSEG=0x0030 \
    /tmp/mcs51_smoke.rel \
    -o /tmp/mcs51_smoke.ihx
```

Expected: `/tmp/mcs51_smoke.ihx` created. Verify: `head -3 /tmp/mcs51_smoke.ihx` shows `:` Intel Hex records.

- [ ] **Step 5: Run under ucSim**

```bash
s51 -t 8051 /tmp/mcs51_smoke.ihx
echo "Exit code: $?"
```

Expected: exit code 42.

If the exit code is not 42, debug by checking the assembly: does `add` correctly compute R2+R4 → A? Check the calling convention in the generated `.asm`.

---

## Task 7: Wave A Commit

- [ ] **Step 1: Stage all Wave A files**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton && git add \
    clang/lib/Basic/Targets/MCS51.h \
    clang/lib/Basic/Targets/MCS51.cpp \
    clang/lib/Basic/CMakeLists.txt \
    clang/lib/Basic/Targets.cpp \
    clang/lib/CodeGen/Targets/MCS51.cpp \
    clang/lib/CodeGen/TargetInfo.h \
    clang/lib/CodeGen/CodeGenModule.cpp \
    clang/lib/CodeGen/CMakeLists.txt \
    clang/test/CodeGen/mcs51-abi.c
```

- [ ] **Step 2: Commit**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton && \
git -c commit.gpgsign=false commit -m \
"clang: add MCS51 TargetInfo and ABI/CodeGen (Wave A)

Enables 'clang -target mcs51-unknown-none-elf -emit-llvm' for C17 sources.

TargetInfo (MCS51.h / MCS51.cpp):
- Type model: int=16, ptr=16, char unsigned, float=soft-IEEE-single
- Data layout: e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8
- MCU table: c8051f410 (64K flash, 4352B RAM)
- Predefined macros: __MCS51__, __C8051F410__, __MCS51_*_SIZE__

ABI/CodeGen (CodeGen/Targets/MCS51.cpp):
- SDCC-compatible: 6 i8 param regs (R2-R7); i8 return in A; i16 in DPTR
- Struct ≤2B direct, struct >2B via hidden sret in R0
- Variadic: all args on stack

AVR-isms removed: MCU table (~200 entries), __flash* addr spaces,
__AVR_* macros, AVRTiny branches, avr-specific builtins.

Verified: ABI FileCheck passes; ucSim smoke test returns 42.

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Task 8: Write Driver FileCheck Tests (TDD — Wave B)

**Files:**
- Create: `clang/test/Driver/mcs51-toolchain.c`

- [ ] **Step 1: Create the driver test file**

```bash
cat > /home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/test/Driver/mcs51-toolchain.c << 'EOF'
// UNSUPPORTED: system-windows
// RUN: %clang -target mcs51-unknown-none-elf -mmcu=c8051f410 \
// RUN:        -### %s 2>&1 | FileCheck %s --check-prefix=CHECK-CC1

// CHECK-CC1: "-cc1"
// CHECK-CC1: "-triple" "mcs51-unknown-none-elf"
// CHECK-CC1: "-target-cpu" "c8051f410"

// Verify the assembler step invokes sdas8051.
// RUN: %clang -target mcs51-unknown-none-elf -mmcu=c8051f410 \
// RUN:        -### -c %s 2>&1 | FileCheck %s --check-prefix=CHECK-AS
// CHECK-AS: "sdas8051"
// CHECK-AS: "-plo"

// Verify the linker step invokes sdld.
// RUN: %clang -target mcs51-unknown-none-elf -mmcu=c8051f410 \
// RUN:        -### %s 2>&1 | FileCheck %s --check-prefix=CHECK-LD
// CHECK-LD: "sdld"
// CHECK-LD: "--out-fmt-ihx"
// CHECK-LD: "CSEG=0x0000"

// Verify -mmcu sets the __C8051F410__ macro.
// RUN: %clang -target mcs51-unknown-none-elf -mmcu=c8051f410 \
// RUN:        -dM -E - < /dev/null 2>&1 | FileCheck %s --check-prefix=CHECK-MCU
// CHECK-MCU: #define __C8051F410__ 1
// CHECK-MCU: #define __MCS51__ 1
EOF
```

- [ ] **Step 2: Verify test fails (driver not yet implemented)**

```bash
cd /home/liz/llvm-mcs51-build && \
  bin/llvm-lit -sv \
  /home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/test/Driver/mcs51-toolchain.c \
  2>&1 | tail -10
```

Expected: FAIL — confirms TDD baseline.

---

## Task 9: Driver ToolChain (`MCS51.h` + `MCS51.cpp`)

**Files:**
- Create: `clang/lib/Driver/ToolChains/MCS51.h`
- Create: `clang/lib/Driver/ToolChains/MCS51.cpp`

- [ ] **Step 1: Create the driver header**

```cpp
// File: clang/lib/Driver/ToolChains/MCS51.h
//===--- MCS51.h - MCS-51 ToolChain Implementations ------------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// Declares the MCS-51 (8051) driver toolchain and assembler/linker tools.
///
//===----------------------------------------------------------------------===//

#ifndef LLVM_CLANG_LIB_DRIVER_TOOLCHAINS_MCS51_H
#define LLVM_CLANG_LIB_DRIVER_TOOLCHAINS_MCS51_H

#include "Gnu.h"
#include "clang/Driver/InputInfo.h"
#include "clang/Driver/Tool.h"
#include "clang/Driver/ToolChain.h"

namespace clang {
namespace driver {
namespace toolchains {

/// MCS-51 toolchain: wraps SDCC (sdas8051 + sdld) as assembler and linker.
class LLVM_LIBRARY_VISIBILITY MCS51ToolChain : public Generic_ELF {
public:
  MCS51ToolChain(const Driver &D, const llvm::Triple &Triple,
                 const llvm::opt::ArgList &Args);

  void AddClangSystemIncludeArgs(
      const llvm::opt::ArgList &DriverArgs,
      llvm::opt::ArgStringList &CC1Args) const override;

  void addClangTargetOptions(
      const llvm::opt::ArgList &DriverArgs,
      llvm::opt::ArgStringList &CC1Args,
      Action::OffloadKind DeviceOffloadKind) const override;

  bool HasNativeLLVMSupport() const override { return true; }

  /// Returns the SDCC installation root (e.g. /usr/share/sdcc), or empty.
  std::string findSDCCInstallation() const;

protected:
  Tool *buildAssembler() const override;
  Tool *buildLinker() const override;

private:
  std::string SDCCRoot; ///< Cached SDCC root path.
};

} // end namespace toolchains

namespace tools {
namespace MCS51 {

/// Invokes sdas8051 to assemble MCS-51 assembly to a relocatable object.
class LLVM_LIBRARY_VISIBILITY Assembler final : public Tool {
public:
  Assembler(const ToolChain &TC)
      : Tool("MCS51::Assembler", "sdas8051", TC) {}

  bool hasIntegratedCPP() const override { return false; }

  void ConstructJob(Compilation &C, const JobAction &JA,
                    const InputInfo &Output, const InputInfoList &Inputs,
                    const llvm::opt::ArgList &TCArgs,
                    const char *LinkingOutput) const override;
};

/// Invokes sdld to link relocatable objects into an Intel Hex file.
class LLVM_LIBRARY_VISIBILITY Linker final : public Tool {
public:
  Linker(const ToolChain &TC) : Tool("MCS51::Linker", "sdld", TC) {}

  bool hasIntegratedCPP() const override { return false; }
  bool isLinkJob() const override { return true; }

  void ConstructJob(Compilation &C, const JobAction &JA,
                    const InputInfo &Output, const InputInfoList &Inputs,
                    const llvm::opt::ArgList &TCArgs,
                    const char *LinkingOutput) const override;
};

} // end namespace MCS51
} // end namespace tools
} // end namespace driver
} // end namespace clang

#endif // LLVM_CLANG_LIB_DRIVER_TOOLCHAINS_MCS51_H
```

- [ ] **Step 2: Create the driver implementation**

```cpp
// File: clang/lib/Driver/ToolChains/MCS51.cpp
//===--- MCS51.cpp - MCS-51 ToolChain Implementations -------------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// MCS-51 (8051) driver toolchain: discovers SDCC and wires
/// sdas8051 (assembler) + sdld (linker) for the C → .ihx pipeline.
///
//===----------------------------------------------------------------------===//

#include "MCS51.h"
#include "CommonArgs.h"
#include "clang/Driver/Compilation.h"
#include "clang/Driver/DriverDiagnostic.h"
#include "clang/Driver/InputInfo.h"
#include "clang/Driver/Options.h"
#include "llvm/Option/ArgList.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/Path.h"
#include "llvm/Support/Process.h"

using namespace clang::driver;
using namespace clang::driver::toolchains;
using namespace clang::driver::tools;
using namespace clang;
using namespace llvm::opt;

// ---------------------------------------------------------------------------
// MCU metadata
// ---------------------------------------------------------------------------

namespace {

struct MCUInfo {
  StringRef Name;
  unsigned FlashSize;
  unsigned RAMSize;
};

} // namespace

static constexpr MCUInfo MCS51Mcus[] = {
    {"c8051f410", 0x10000, 0x1100},
};

// ---------------------------------------------------------------------------
// MCS51ToolChain
// ---------------------------------------------------------------------------

std::string MCS51ToolChain::findSDCCInstallation() const {
  // 1. $SDCC_HOME environment variable.
  if (auto Env = llvm::sys::Process::GetEnv("SDCC_HOME"))
    if (llvm::sys::fs::is_directory(*Env))
      return *Env;

  // 2. Parent directory of `sdcc` on PATH.
  if (auto SDCCPath = llvm::sys::findProgramByName("sdcc")) {
    llvm::SmallString<256> Parent(*SDCCPath);
    llvm::sys::path::remove_filename(Parent); // strip /bin/sdcc → /bin
    llvm::sys::path::remove_filename(Parent); // strip /bin → root
    if (llvm::sys::fs::is_directory(Parent))
      return std::string(Parent);
  }

  // 3. Well-known installation paths.
  static const StringRef CommonPaths[] = {
      "/usr/local/share/sdcc",
      "/usr/share/sdcc",
  };
  for (StringRef P : CommonPaths)
    if (llvm::sys::fs::is_directory(P))
      return std::string(P);

  return "";
}

MCS51ToolChain::MCS51ToolChain(const Driver &D, const llvm::Triple &Triple,
                                const ArgList &Args)
    : Generic_ELF(D, Triple, Args) {
  SDCCRoot = findSDCCInstallation();

  if (SDCCRoot.empty() && !Args.hasArg(options::OPT_nostdlib) &&
      !Args.hasArg(options::OPT_nodefaultlibs))
    D.Diag(diag::warn_drv_mcs51_sdcc_not_found);
}

void MCS51ToolChain::AddClangSystemIncludeArgs(const ArgList &DriverArgs,
                                               ArgStringList &CC1Args) const {
  if (DriverArgs.hasArg(options::OPT_nostdinc) ||
      DriverArgs.hasArg(options::OPT_nostdlibinc) || SDCCRoot.empty())
    return;

  // Add $(SDCC_HOME)/include/mcs51 and $(SDCC_HOME)/include.
  for (StringRef Sub : {"include/mcs51", "include"}) {
    llvm::SmallString<256> Dir(SDCCRoot);
    llvm::sys::path::append(Dir, Sub);
    if (llvm::sys::fs::is_directory(Dir))
      addSystemInclude(DriverArgs, CC1Args, Dir);
  }
}

void MCS51ToolChain::addClangTargetOptions(
    const ArgList &DriverArgs, ArgStringList &CC1Args,
    Action::OffloadKind) const {
  // MCS51 does not use .init_array or __cxa_atexit (no runtime support).
  if (!DriverArgs.hasFlag(options::OPT_fuse_init_array,
                          options::OPT_fno_use_init_array, false))
    CC1Args.push_back("-fno-use-init-array");
  if (!DriverArgs.hasFlag(options::OPT_fuse_cxa_atexit,
                          options::OPT_fno_use_cxa_atexit, false))
    CC1Args.push_back("-fno-use-cxa-atexit");
}

Tool *MCS51ToolChain::buildAssembler() const {
  return new tools::MCS51::Assembler(*this);
}

Tool *MCS51ToolChain::buildLinker() const {
  return new tools::MCS51::Linker(*this);
}

// ---------------------------------------------------------------------------
// tools::MCS51::Assembler
// ---------------------------------------------------------------------------

void tools::MCS51::Assembler::ConstructJob(Compilation &C,
                                           const JobAction &JA,
                                           const InputInfo &Output,
                                           const InputInfoList &Inputs,
                                           const ArgList &Args,
                                           const char *LinkingOutput) const {
  ArgStringList CmdArgs;

  // sdas8051 -plo <output.rel> <input.asm>
  CmdArgs.push_back("-plo");
  CmdArgs.push_back(Output.getFilename());

  for (const InputInfo &II : Inputs)
    CmdArgs.push_back(II.getFilename());

  const char *Exec = Args.MakeArgString(getToolChain().GetProgramPath("sdas8051"));
  C.addCommand(std::make_unique<Command>(JA, *this,
                                         ResponseFileSupport::None(),
                                         Exec, CmdArgs, Inputs, Output));
}

// ---------------------------------------------------------------------------
// tools::MCS51::Linker
// ---------------------------------------------------------------------------

void tools::MCS51::Linker::ConstructJob(Compilation &C, const JobAction &JA,
                                        const InputInfo &Output,
                                        const InputInfoList &Inputs,
                                        const ArgList &Args,
                                        const char *LinkingOutput) const {
  const auto &TC =
      static_cast<const MCS51ToolChain &>(getToolChain());
  ArgStringList CmdArgs;

  // sdld -m -w -c --out-fmt-ihx -b CSEG=0x0000 -b DSEG=0x0030
  CmdArgs.push_back("-m");
  CmdArgs.push_back("-w");
  CmdArgs.push_back("-c");
  CmdArgs.push_back("--out-fmt-ihx");
  CmdArgs.push_back("-b");
  CmdArgs.push_back("CSEG=0x0000");
  CmdArgs.push_back("-b");
  CmdArgs.push_back("DSEG=0x0030");

  // Link SDCC small-model runtime library if available.
  std::string SDCCRoot = TC.findSDCCInstallation();
  if (!SDCCRoot.empty()) {
    llvm::SmallString<256> Lib(SDCCRoot);
    llvm::sys::path::append(Lib, "lib", "small", "mcs51.lib");
    if (llvm::sys::fs::exists(Lib))
      CmdArgs.push_back(Args.MakeArgString(Lib));
  }

  // Input relocatable objects.
  for (const InputInfo &II : Inputs)
    CmdArgs.push_back(II.getFilename());

  CmdArgs.push_back("-o");
  CmdArgs.push_back(Output.getFilename());

  const char *Exec =
      Args.MakeArgString(getToolChain().GetProgramPath("sdld"));
  C.addCommand(std::make_unique<Command>(JA, *this,
                                         ResponseFileSupport::None(),
                                         Exec, CmdArgs, Inputs, Output));
}
```

> **Note on `diag::warn_drv_mcs51_sdcc_not_found`:** This diagnostic ID does not yet exist. Add it to `clang/include/clang/Basic/DiagnosticDriverKinds.td` before building:
>
> ```
> def warn_drv_mcs51_sdcc_not_found : Warning<
>   "SDCC installation not found; install SDCC or set SDCC_HOME">,
>   InGroup<InvalidCommandLineArgument>;
> ```

---

## Task 10: Register Driver (CMakeLists + Driver.cpp + DiagnosticDriverKinds.td)

**Files:**
- Modify: `clang/lib/Driver/CMakeLists.txt:47`
- Modify: `clang/lib/Driver/Driver.cpp:13` and `:6486`
- Modify: `clang/include/clang/Basic/DiagnosticDriverKinds.td`

- [ ] **Step 1: Add diagnostic to DiagnosticDriverKinds.td**

Find a suitable alphabetical position (near other `warn_drv_*` entries) in `clang/include/clang/Basic/DiagnosticDriverKinds.td` and add:

```
def warn_drv_mcs51_sdcc_not_found : Warning<
  "SDCC installation not found; install SDCC or set SDCC_HOME">,
  InGroup<InvalidCommandLineArgument>;
```

- [ ] **Step 2: Add MCS51.cpp to Driver CMakeLists**

In `clang/lib/Driver/CMakeLists.txt`, after line 47 (`ToolChains/AVR.cpp`), add:

```
  ToolChains/MCS51.cpp
```

- [ ] **Step 3: Add include to Driver.cpp**

In `clang/lib/Driver/Driver.cpp`, after line 13 (`#include "ToolChains/AVR.h"`), add:

```cpp
#include "ToolChains/MCS51.h"
```

- [ ] **Step 4: Add case to Driver.cpp TC selection**

In `clang/lib/Driver/Driver.cpp`, find the block with `case llvm::Triple::avr:` (around line 6485). Add immediately after its closing `break;`:

```cpp
      case llvm::Triple::mcs51:
        TC = std::make_unique<toolchains::MCS51ToolChain>(*this, Target, Args);
        break;
```

- [ ] **Step 5: Build**

```bash
cd /home/liz/llvm-mcs51-build && ninja clang -j$(nproc) 2>&1 | tail -5
```

Expected: build succeeds.

- [ ] **Step 6: Run driver FileCheck tests**

```bash
cd /home/liz/llvm-mcs51-build && \
  bin/llvm-lit -sv \
  /home/liz/llvm-mcs51/.worktrees/feat-skeleton/clang/test/Driver/mcs51-toolchain.c
```

Expected: PASS. If the `sdas8051`/`sdld` checks fail, verify SDCC is installed:

```bash
which sdas8051 sdld && echo "SDCC OK"
```

---

## Task 11: Wave B ucSim Smoke Test (Full Pipeline)

- [ ] **Step 1: Compile C → .ihx via driver**

```bash
/home/liz/llvm-mcs51-build/bin/clang \
    -target mcs51-unknown-none-elf \
    -mmcu=c8051f410 \
    -O1 \
    /tmp/mcs51_smoke.c \
    -o /tmp/mcs51_smoke_drv.ihx
```

Expected: `/tmp/mcs51_smoke_drv.ihx` created with `:` Intel Hex records.

If the build fails, inspect what commands the driver is generating:

```bash
/home/liz/llvm-mcs51-build/bin/clang \
    -target mcs51-unknown-none-elf \
    -mmcu=c8051f410 \
    -O1 \
    /tmp/mcs51_smoke.c \
    -o /tmp/mcs51_smoke_drv.ihx \
    -###
```

- [ ] **Step 2: Run under ucSim**

```bash
s51 -t 8051 /tmp/mcs51_smoke_drv.ihx
echo "Exit code: $?"
```

Expected: exit code 42.

- [ ] **Step 3: Verify both existing e2e tests still pass**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton && \
  bash tests/e2e/run_ret42.sh && \
  bash tests/e2e/run_add_two.sh && \
  echo "Regression check: OK"
```

Expected: both scripts exit 0.

---

## Task 12: Wave B Commit

- [ ] **Step 1: Stage all Wave B files**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton && git add \
    clang/include/clang/Basic/DiagnosticDriverKinds.td \
    clang/lib/Driver/ToolChains/MCS51.h \
    clang/lib/Driver/ToolChains/MCS51.cpp \
    clang/lib/Driver/CMakeLists.txt \
    clang/lib/Driver/Driver.cpp \
    clang/test/Driver/mcs51-toolchain.c
```

- [ ] **Step 2: Commit**

```bash
cd /home/liz/llvm-mcs51/.worktrees/feat-skeleton && \
git -c commit.gpgsign=false commit -m \
"clang: add MCS51 driver toolchain (Wave B)

Enables 'clang -target mcs51-unknown-none-elf -mmcu=c8051f410 src.c -o out.ihx'.

Pipeline: Clang CC1 → llc (MCS51 backend) → sdas8051 → sdld → .ihx
SDCC discovery: SDCC_HOME env, 'which sdcc', /usr/share/sdcc fallback

MCS51ToolChain:
- Inherits Generic_ELF
- Adds $(SDCC_HOME)/include/mcs51 to system include path
- Disables .init_array and __cxa_atexit (no runtime support)
- Emits warn_drv_mcs51_sdcc_not_found if SDCC not found

MCS51::Assembler: sdas8051 -plo <out.rel> <in.asm>
MCS51::Linker:    sdld -m -w -c --out-fmt-ihx -b CSEG=0x0000 -b DSEG=0x0030

AVR-isms removed: MCU family/section-address tables, avr-gcc/avr-ld/avrdude
invocations, avr-libc path detection, GCC installation search.

Verified: driver FileCheck passes; full pipeline ucSim smoke returns 42;
existing e2e tests (ret42, add_two) still pass.

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

---

## Self-Review

**Spec coverage check:**
- ✅ TargetInfo: Tasks 2–4
- ✅ ABI/CodeGen (SDCC-compatible): Task 5
- ✅ Driver/ToolChain: Tasks 9–10
- ✅ Registration (all 5 files): Tasks 4 + 10
- ✅ Wave A/B commit split: Tasks 7 + 12
- ✅ ucSim after every wave: Tasks 6 + 11
- ✅ C17 default: handled by Clang language standard flag (not overridden)
- ✅ SDCC-compatible ABI: Task 5 (`ParamRegs=6`, `RetRegs=2`, SDCC `i8 → 2 slots` rule)
- ✅ Upstream-quality: Doxygen on all declarations, LLVM copyright headers
- ✅ Diagnostic for missing SDCC: `warn_drv_mcs51_sdcc_not_found` in Task 10

**Open from spec:**
- Named address spaces (`__code`, `__idata`, etc.) — deferred per spec; no task added.
- C++ ABI — deferred per spec; no task added.
- `MCS51InterruptAttr` — deferred; `setTargetAttributes` left as stub comment.

**Type/name consistency check:** `createMCS51TargetCodeGenInfo` declared in TargetInfo.h (Task 5), defined in `MCS51.cpp` (Task 5), dispatched in `CodeGenModule.cpp` (Task 5) — consistent. `MCS51ToolChain` declared in `MCS51.h` (Task 9), registered in `Driver.cpp` (Task 10) — consistent. `findSDCCInstallation()` declared in `MCS51.h` and defined in `MCS51.cpp` — consistent.
