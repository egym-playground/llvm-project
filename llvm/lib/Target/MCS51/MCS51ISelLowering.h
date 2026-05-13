//===-- MCS51ISelLowering.h - MCS51 DAG Lowering Interface ------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// \brief Defines the MCS51 target lowering interface used to translate LLVM
/// SelectionDAG nodes into MCS-51 instructions.
///
/// Covered by this file:
/// - MCS51ISD node types (RET_FLAG, RETI_GLUE, CALL, CALL_IND, BR, BRIND,
///   BRCOND_*, CLR_C, CMP)
/// - LowerFormalArguments: i8 args in R2–R7, i16 args in DPTR or register
/// pairs;
///   stack spill for >6 i8 arguments (Phase 4)
/// - LowerCall / LowerReturn: LCALL, i8 return in A, i16 return in DPTR,
///   i32 return truncated to i8 in A for SDCC-style main() exit codes
/// - LowerOperation: BR, BRCOND (JZ/JNZ/JC/JNC/JB/JNB), BR_CC for unsigned
///   and signed i8 icmp, unsigned i16 icmp (Phase 4), zero_extend i8→i16
///   (Phase 4), global-address lowering (Phase 4)
/// - LowerBRIND: indirect branch via JMP @A+DPTR, using R6/R7 as temporaries
///   (Phase 3)
///
/// \note Truly dynamic indirect calls (address not statically resolvable at
///       lowering time) are not yet supported and invoke report_fatal_error.
///       The BRIND / CALL_IND paths handle the common case of a pointer value
///       already resident in a register pair.
///
//===----------------------------------------------------------------------===//

#ifndef LLVM_LIB_TARGET_MCS51_MCS51ISELLOWERING_H
#define LLVM_LIB_TARGET_MCS51_MCS51ISELLOWERING_H

#include "llvm/CodeGen/CallingConvLower.h"
#include "llvm/CodeGen/TargetLowering.h"

namespace llvm {

class MCS51TargetMachine;
class MachineBasicBlock;
class MachineInstr;

namespace MCS51ISD {
enum NodeType : unsigned {
  FIRST_NUMBER = ISD::BUILTIN_OP_END,
  RET_FLAG,
  RETI_GLUE,
  CALL,
  CALL_IND,
  BR,
  BRIND,
  BRCOND_EQZ,
  BRCOND_NEZ,
  BRCOND_C,
  BRCOND_NC,
  BRCOND_SLT,
  BRCOND_NSLT,
  CLR_C,
  CMP,
};
} // namespace MCS51ISD

class MCS51TargetLowering : public TargetLowering {
public:
  explicit MCS51TargetLowering(const MCS51TargetMachine &TM);

  const char *getTargetNodeName(unsigned Opcode) const override;

  SDValue LowerFormalArguments(SDValue Chain, CallingConv::ID CallConv,
                               bool isVarArg,
                               const SmallVectorImpl<ISD::InputArg> &Ins,
                               const SDLoc &dl, SelectionDAG &DAG,
                               SmallVectorImpl<SDValue> &InVals) const override;

  SDValue LowerCall(CallLoweringInfo &CLI,
                    SmallVectorImpl<SDValue> &InVals) const override;

  bool CanLowerReturn(CallingConv::ID CallConv, MachineFunction &MF,
                      bool isVarArg,
                      const SmallVectorImpl<ISD::OutputArg> &Outs,
                      LLVMContext &Context) const override;

  SDValue LowerReturn(SDValue Chain, CallingConv::ID CallConv, bool isVarArg,
                      const SmallVectorImpl<ISD::OutputArg> &Outs,
                      const SmallVectorImpl<SDValue> &OutVals, const SDLoc &dl,
                      SelectionDAG &DAG) const override;

  SDValue LowerOperation(SDValue Op, SelectionDAG &DAG) const override;

  MachineBasicBlock *
  EmitInstrWithCustomInserter(MachineInstr &MI,
                              MachineBasicBlock *MBB) const override;

private:
  SDValue LowerBR(SDValue Op, SelectionDAG &DAG) const;
  SDValue LowerBRIND(SDValue Op, SelectionDAG &DAG) const;
  SDValue LowerBRCOND(SDValue Op, SelectionDAG &DAG) const;
  SDValue LowerBR_CC(SDValue Op, SelectionDAG &DAG) const;
  SDValue LowerGlobalAddress(SDValue Op, SelectionDAG &DAG) const;
  SDValue LowerZERO_EXTEND(SDValue Op, SelectionDAG &DAG) const;
};

} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCS51ISELLOWERING_H
