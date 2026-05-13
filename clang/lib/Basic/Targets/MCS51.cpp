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
