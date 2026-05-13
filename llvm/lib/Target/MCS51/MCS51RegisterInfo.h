//===-- MCS51RegisterInfo.h - MCS51 Register Information --------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// \brief Defines the MCS51 register file and register allocation constraints.
///
/// Register classes (defined in MCS51RegisterInfo.td):
///   - GR8   — general-purpose 8-bit: A, R0–R7
///   - GR16  — 16-bit pair: DPTR (DPH:DPL)
///   - RI    — indirect-addressing registers: R0, R1 (used with @Ri)
///
/// Reserved registers (getReservedRegs):
///   - SP  — hardware stack pointer (upward-growing, idata space)
///   - PC  — program counter
///   - PSW — program status word
///
/// Calling convention (see also MCS51CallingConv.td):
///   - i8 arguments: R2–R7 (caller-saved)
///   - i8 return value: A
///   - i16 return value: DPTR
///
/// Frame index elimination:
///   eliminateFrameIndex rewrites frame-index operands to SP-relative direct
///   byte addresses; it does not use a frame pointer.
///
//===----------------------------------------------------------------------===//

#ifndef LLVM_LIB_TARGET_MCS51_MCS51REGISTERINFO_H
#define LLVM_LIB_TARGET_MCS51_MCS51REGISTERINFO_H

#include "llvm/ADT/BitVector.h"
#include "llvm/CodeGen/TargetRegisterInfo.h"

#define GET_REGINFO_HEADER
#include "MCS51GenRegisterInfo.inc"

namespace llvm {

class MCS51RegisterInfo : public MCS51GenRegisterInfo {
public:
  MCS51RegisterInfo();

  const uint16_t *
  getCalleeSavedRegs(const MachineFunction *MF = nullptr) const override;
  BitVector getReservedRegs(const MachineFunction &MF) const override;

  bool eliminateFrameIndex(MachineBasicBlock::iterator MI, int SPAdj,
                           unsigned FIOperandNum,
                           RegScavenger *RS = nullptr) const override;

  Register getFrameRegister(const MachineFunction &MF) const override;
};

} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCS51REGISTERINFO_H
