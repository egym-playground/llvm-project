//===-- MCS51FrameLowering.h - MCS51 Frame Lowering -------------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// \brief Defines the MCS51 frame lowering class responsible for prologue and
/// epilogue code generation.
///
/// The MCS-51 stack grows upward (SP post-increments on PUSH); the ABI uses
/// the hardware SP register directly.  There is no dedicated frame pointer —
/// hasFP() always returns false.
///
/// Prologue/epilogue:
///   - Saves each callee-saved register via PUSH dir (direct-address push).
///   - Restores them in reverse order via POP dir on return.
///
/// Frame index resolution:
///   - getFrameIndexReference computes the SP-relative byte offset for each
///     frame object; eliminateFrameIndex (in MCS51RegisterInfo) rewrites the
///     MI operand to the resolved direct address.
///
//===----------------------------------------------------------------------===//

#ifndef LLVM_LIB_TARGET_MCS51_MCS51FRAMELOWERING_H
#define LLVM_LIB_TARGET_MCS51_MCS51FRAMELOWERING_H

#include "llvm/CodeGen/TargetFrameLowering.h"

namespace llvm {

class MCS51FrameLowering : public TargetFrameLowering {
public:
  MCS51FrameLowering();

  void emitPrologue(MachineFunction &MF, MachineBasicBlock &MBB) const override;
  void emitEpilogue(MachineFunction &MF, MachineBasicBlock &MBB) const override;
  bool hasFP(const MachineFunction &MF) const override;
  StackOffset getFrameIndexReference(const MachineFunction &MF, int FI,
                                     Register &FrameReg) const override;
};

} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCS51FRAMELOWERING_H
