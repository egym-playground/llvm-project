//===-- MCS51InstrInfo.h - MCS51 Instruction Information --------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// \brief Defines the MCS51 instruction-info class and exposes the register
/// info subobject used by the register allocator.
///
/// Instruction coverage (Phase 2 + Phase 4 additions):
///   - i8 arithmetic : ADD A,#imm / ADD A,Rn / SUBB A,#imm / SUBB A,Rn
///   - i8 logic      : ANL / ORL / XRL (immediate and Rn forms)
///   - i8 inc/dec    : INC A / INC Rn / DEC A / DEC Rn
///   - Register copy : MOV A,Rn / MOV Rn,A  (via copyPhysReg)
///   - i16 / DPTR    : MOV DPTR,#imm16 / INC DPTR
///   - idata memory  : MOV A,@Ri / MOV @Ri,A / MOVX A,@DPTR / MOVX @DPTR,A
///                     MOV A,direct
///   - Branches      : LJMP / JZ / JNZ / JC / JNC / CLR C
///   - Stack frame   : PUSH dir / POP dir
///   - Calls         : LCALL addr16
///   - insertBranch  : unconditional LJMP (Phase 4); conditional insertBranch
///                     not yet implemented
///
/// copyPhysReg supports A↔Rn copies; unsupported pairs invoke
/// report_fatal_error.
///
//===----------------------------------------------------------------------===//

#ifndef LLVM_LIB_TARGET_MCS51_MCS51INSTRINFO_H
#define LLVM_LIB_TARGET_MCS51_MCS51INSTRINFO_H

#include "MCS51RegisterInfo.h"
#include "llvm/ADT/ArrayRef.h"
#include "llvm/CodeGen/TargetInstrInfo.h"

#define GET_INSTRINFO_HEADER
#include "MCS51GenInstrInfo.inc"

namespace llvm {

class MCS51InstrInfo : public MCS51GenInstrInfo {
public:
  MCS51InstrInfo();

  const MCS51RegisterInfo &getRegisterInfo() const { return RI; }

  void copyPhysReg(MachineBasicBlock &MBB, MachineBasicBlock::iterator MI,
                   const DebugLoc &DL, MCRegister DestReg, MCRegister SrcReg,
                   bool KillSrc) const override;

  void storeRegToStackSlot(MachineBasicBlock &MBB,
                           MachineBasicBlock::iterator MI, Register SrcReg,
                           bool isKill, int FrameIdx,
                           const TargetRegisterClass *RC,
                           const TargetRegisterInfo *TRI,
                           Register VReg) const override;

  void loadRegFromStackSlot(MachineBasicBlock &MBB,
                            MachineBasicBlock::iterator MI, Register DestReg,
                            int FrameIdx, const TargetRegisterClass *RC,
                            const TargetRegisterInfo *TRI,
                            Register VReg) const override;

  bool expandPostRAPseudo(MachineInstr &MI) const override;

  /// Insert one or more branches into \p MBB at the end of the block.
  ///
  /// Only unconditional branches (\p Cond empty and \p FBB null) are currently
  /// supported.  A conditional or two-way branch request invokes
  /// \c report_fatal_error because \c analyzeBranch and \c removeBranch are not
  /// yet implemented and the three must remain consistent.
  ///
  /// Emits a single 3-byte \c LJMP instruction (opcode + 2-byte absolute
  /// address) and increments \p *BytesAdded by 3 when the pointer is non-null.
  ///
  /// \returns The number of instructions inserted (always 1 for the
  ///          unconditional case).
  unsigned insertBranch(MachineBasicBlock &MBB, MachineBasicBlock *TBB,
                        MachineBasicBlock *FBB, ArrayRef<MachineOperand> Cond,
                        const DebugLoc &DL,
                        int *BytesAdded = nullptr) const override;

private:
  MCS51RegisterInfo RI;
};

} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCS51INSTRINFO_H
