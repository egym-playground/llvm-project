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

    // Aggregate ≤ 2 bytes: coerce to i8 or i16 for A / DPTR return.
    if (isAggregateTypeForABI(Ty) && TySize <= RetRegs * 8) {
      llvm::Type *CoerceTy = llvm::Type::getIntNTy(getVMContext(), TySize);
      return ABIArgInfo::getDirect(CoerceTy);
    }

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
