#include "MCS51ISelLowering.h"

#include "MCS51Subtarget.h"
#include "MCS51TargetMachine.h"
#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/ADT/STLExtras.h"
#include "llvm/ADT/Twine.h"
#include "llvm/CodeGen/CallingConvLower.h"
#include "llvm/CodeGen/MachineBasicBlock.h"
#include "llvm/CodeGen/MachineFrameInfo.h"
#include "llvm/CodeGen/MachineFunction.h"
#include "llvm/CodeGen/MachineInstrBuilder.h"
#include "llvm/CodeGen/SelectionDAG.h"
#include "llvm/IR/Function.h"
#include "llvm/Support/ErrorHandling.h"
#include <optional>

namespace llvm {

static SDValue getI16Byte(SDValue Value, unsigned SubReg, const SDLoc &DL,
                          SelectionDAG &DAG);
static SDValue buildI16FromBytes(SDValue Lo, SDValue Hi, const SDLoc &DL,
                                 SelectionDAG &DAG);

static bool CC_MCS51_IdataPtr(unsigned &ValNo, MVT &ValVT, MVT &LocVT,
                              CCValAssign::LocInfo &LocInfo,
                              ISD::ArgFlagsTy &ArgFlags, CCState &State) {
  if (ArgFlags.getPointerAddrSpace() == 2) {
    static const MCPhysReg XDataPtrRegs[] = {MCS51::DPTR};
    if (Register Reg = State.AllocateReg(XDataPtrRegs)) {
      LocVT = MVT::i16;
      State.addLoc(CCValAssign::getReg(ValNo, ValVT, Reg, LocVT,
                                       CCValAssign::Full));
      return true;
    }
    return false;
  }

  static const MCPhysReg PtrRegs[] = {MCS51::R0, MCS51::R1};
  if (Register Reg = State.AllocateReg(PtrRegs)) {
    LocVT = MVT::i8;
    State.addLoc(CCValAssign::getReg(ValNo, ValVT, Reg, LocVT,
                                     CCValAssign::Full));
    return true;
  }

  return false;
}

#include "MCS51GenCallingConv.inc"

MCS51TargetLowering::MCS51TargetLowering(const MCS51TargetMachine &TM)
    : TargetLowering(TM) {
  const MCS51Subtarget &STI = *TM.getSubtargetImpl();

  addRegisterClass(MVT::i8, &MCS51::GR8RegClass);
  addRegisterClass(MVT::i16, &MCS51::GR16RegClass);

  setOperationAction(ISD::ADD, MVT::i8, Legal);
  setOperationAction(ISD::SUB, MVT::i8, Legal);
  setOperationAction(ISD::ADDC, MVT::i8, Legal);
  setOperationAction(ISD::ADDE, MVT::i8, Legal);
  setOperationAction(ISD::SUBC, MVT::i8, Expand);
  setOperationAction(ISD::SUBE, MVT::i8, Legal);
  setOperationAction(ISD::AND, MVT::i8, Legal);
  setOperationAction(ISD::OR, MVT::i8, Legal);
  setOperationAction(ISD::XOR, MVT::i8, Legal);
  setOperationAction(ISD::MUL, MVT::i8, Legal);
  setOperationAction(ISD::UDIV, MVT::i8, Legal);
  setOperationAction(ISD::UREM, MVT::i8, Legal);
  setOperationAction(ISD::LOAD, MVT::i8, Custom);
  setOperationAction(ISD::STORE, MVT::i8, Custom);
  setOperationAction(ISD::GlobalAddress, MVT::i16, Custom);
  setOperationAction(ISD::ADD, MVT::i16, Custom);
  setOperationAction(ISD::SUB, MVT::i16, Custom);
  setOperationAction(ISD::MUL, MVT::i16, Custom);
  setOperationAction(ISD::SDIV, MVT::i16, Custom);
  setOperationAction(ISD::SREM, MVT::i16, Custom);
  setOperationAction(ISD::UDIV, MVT::i16, Custom);
  setOperationAction(ISD::UREM, MVT::i16, Custom);
  setOperationAction(ISD::SHL, MVT::i16, Custom);
  setOperationAction(ISD::SRL, MVT::i16, Custom);
  setOperationAction(ISD::SRA, MVT::i16, Custom);
  setOperationAction(ISD::LOAD, MVT::i16, Legal);
  setOperationAction(ISD::STORE, MVT::i16, Legal);
  setOperationAction(ISD::ZERO_EXTEND, MVT::i16, Custom);
  setOperationAction(ISD::ANY_EXTEND, MVT::i16, Custom);
  setOperationAction(ISD::ADD, MVT::i32, Expand);
  setOperationAction(ISD::SUB, MVT::i32, Expand);
  setOperationAction(ISD::ZERO_EXTEND, MVT::i16, Custom);
  setOperationAction(ISD::SIGN_EXTEND, MVT::i16, Expand);
  setOperationAction(ISD::TRUNCATE, MVT::i8, Custom);
  setOperationAction(ISD::BR, MVT::Other, Custom);
  setOperationAction(ISD::BRIND, MVT::Other, Custom);
  setOperationAction(ISD::BRCOND, MVT::Other, Custom);
  setOperationAction(ISD::BR_CC, MVT::i8, Custom);
  setOperationAction(ISD::BR_CC, MVT::i16, Custom);

  computeRegisterProperties(STI.getRegisterInfo());

  setBooleanContents(ZeroOrOneBooleanContent);
  setSchedulingPreference(Sched::RegPressure);
  setStackPointerRegisterToSaveRestore(MCS51::SP);
}

const char *MCS51TargetLowering::getTargetNodeName(unsigned Opcode) const {
  static constexpr const char *Names[] = {
      "MCS51ISD::RET_FLAG",    "MCS51ISD::RETI_GLUE",
      "MCS51ISD::CALL",        "MCS51ISD::CALL_IND",
      "MCS51ISD::BR",          "MCS51ISD::BRIND",
      "MCS51ISD::BRCOND_EQZ",  "MCS51ISD::BRCOND_NEZ",
      "MCS51ISD::BRCOND_C",    "MCS51ISD::BRCOND_NC",
      "MCS51ISD::BRCOND_SLT",  "MCS51ISD::BRCOND_NSLT",
      "MCS51ISD::CLR_C",       "MCS51ISD::CMP",
  };

  const unsigned Index = Opcode - MCS51ISD::FIRST_NUMBER - 1;
  static_assert(MCS51ISD::RET_FLAG == MCS51ISD::FIRST_NUMBER + 1,
                "getTargetNodeName index assumes RET_FLAG is the first node");
  return Index < std::size(Names) ? Names[Index] : nullptr;
}

static MCPhysReg getShadowArgReg(MCPhysReg Reg) {
  switch (Reg) {
  case MCS51::R2:
    return MCS51::R3;
  case MCS51::R4:
    return MCS51::R5;
  case MCS51::R6:
    return MCS51::R7;
  default:
    report_fatal_error("MCS51: unsupported i16 argument register pair");
  }
}

static std::pair<SDValue, SDValue>
splitIndirectTargetBytes(SDValue Target, const SDLoc &DL, SelectionDAG &DAG) {
  auto makeI8 = [&](SDValue Value) {
    return DAG.getZExtOrTrunc(Value, DL, MVT::i8);
  };

  if (auto *CN = dyn_cast<ConstantSDNode>(Target)) {
    const uint16_t Addr = static_cast<uint16_t>(CN->getZExtValue());
    return {DAG.getConstant(Addr & 0xff, DL, MVT::i8),
            DAG.getConstant((Addr >> 8) & 0xff, DL, MVT::i8)};
  }

  if (Target.getOpcode() == ISD::BUILD_PAIR)
    return {makeI8(Target.getOperand(0)), makeI8(Target.getOperand(1))};

  if ((Target.getOpcode() == ISD::ZERO_EXTEND ||
       Target.getOpcode() == ISD::ANY_EXTEND) &&
      Target.getOperand(0).getValueType() == MVT::i8)
    return {makeI8(Target.getOperand(0)), DAG.getConstant(0, DL, MVT::i8)};

  if (Target.getValueType() == MVT::i8)
    return {makeI8(Target), DAG.getConstant(0, DL, MVT::i8)};

  report_fatal_error(
      "MCS51: unsupported indirect target form for prototype lowering");
}

static void copyIndirectTargetToTempRegs(SDValue LoByte, SDValue HiByte,
                                         SDValue &Chain, SDValue &Glue,
                                         const SDLoc &DL, SelectionDAG &DAG) {
  Chain = DAG.getCopyToReg(Chain, DL, MCS51::R7, LoByte, Glue);
  Glue = Chain.getValue(1);
  Chain = DAG.getCopyToReg(Chain, DL, MCS51::R6, HiByte, Glue);
  Glue = Chain.getValue(1);
}

static bool usesIndirectTempRegs(
    const SmallVectorImpl<std::pair<MCPhysReg, SDValue>> &RegsToPass) {
  return llvm::any_of(RegsToPass, [](const auto &Reg) {
    return Reg.first == MCS51::R6 || Reg.first == MCS51::R7;
  });
}

static SDValue lowerIncomingRegPairArg(const CCValAssign &VA,
                                        MachineFunction &MF, SDValue Chain,
                                        const SDLoc &DL, SelectionDAG &DAG) {
  Register LoReg = MF.addLiveIn(VA.getLocReg(), &MCS51::RN8RegClass);
  Register HiReg =
      MF.addLiveIn(getShadowArgReg(VA.getLocReg()), &MCS51::RN8RegClass);
  SDValue Lo = DAG.getCopyFromReg(Chain, DL, LoReg, MVT::i8);
  SDValue Hi = DAG.getCopyFromReg(Chain, DL, HiReg, MVT::i8);
  return DAG.getNode(ISD::BUILD_PAIR, DL, MVT::i16, Lo, Hi);
}

static SDValue lowerIncomingRegArg(const CCValAssign &VA, MachineFunction &MF,
                                   SDValue Chain, const SDLoc &DL,
                                   SelectionDAG &DAG) {
  const TargetRegisterClass *RC = nullptr;
  if (VA.getLocVT() == MVT::i8)
    RC = &MCS51::GR8RegClass;
  else if (VA.getLocVT() == MVT::i16)
    RC = &MCS51::GR16RegClass;
  else
    report_fatal_error(
        "MCS51: unsupported argument type in LowerFormalArguments");

  Register VReg = MF.addLiveIn(VA.getLocReg(), RC);
  return DAG.getCopyFromReg(Chain, DL, VReg, VA.getLocVT());
}

static SDValue lowerIncomingStackArg(const CCValAssign &VA, MachineFunction &MF,
                                     SDValue Chain, const SDLoc &DL,
                                     SelectionDAG &DAG) {
  MachineFrameInfo &MFI = MF.getFrameInfo();
  const int Offset = static_cast<int>(VA.getLocMemOffset());

  if (VA.getLocVT() == MVT::i8) {
    const int FI = MFI.CreateFixedObject(1, -Offset - 2, true);
    SDValue FIN = DAG.getFrameIndex(FI, MVT::i16);
    return DAG.getLoad(MVT::i8, DL, Chain, FIN,
                       MachinePointerInfo::getFixedStack(MF, FI));
  }

  if (VA.getLocVT() == MVT::i16) {
    const int LoFI = MFI.CreateFixedObject(1, -Offset - 3, true);
    const int HiFI = MFI.CreateFixedObject(1, -Offset - 2, true);
    SDValue LoFIN = DAG.getFrameIndex(LoFI, MVT::i16);
    SDValue HiFIN = DAG.getFrameIndex(HiFI, MVT::i16);
    SDValue Lo = DAG.getLoad(MVT::i8, DL, Chain, LoFIN,
                             MachinePointerInfo::getFixedStack(MF, LoFI));
    SDValue Hi = DAG.getLoad(MVT::i8, DL, Chain, HiFIN,
                             MachinePointerInfo::getFixedStack(MF, HiFI));
    return DAG.getNode(ISD::BUILD_PAIR, DL, MVT::i16, Lo, Hi);
  }

  report_fatal_error("MCS51: unsupported stack argument type");
}

static void expandInputArg(const ISD::InputArg &In, bool ExpandI32,
                           SmallVectorImpl<ISD::InputArg> &ExpandedIns) {
  if (!ExpandI32) {
    ExpandedIns.push_back(In);
    return;
  }

  const unsigned NumBytes = In.VT == MVT::i32 ? 4 : 2;
  for (unsigned Byte = 0; Byte != NumBytes; ++Byte)
    ExpandedIns.emplace_back(In.Flags, MVT::i8, MVT::i8, In.Used,
                             In.OrigArgIndex, In.PartOffset + Byte);
}

static SDValue getI32Byte(SDValue Value, unsigned Byte, const SDLoc &DL,
                          SelectionDAG &DAG) {
  assert(Byte < 4 && "expected i32 byte index 0–3");
  if (Byte == 0)
    return DAG.getZExtOrTrunc(Value, DL, MVT::i8);

  SDValue Shifted = DAG.getNode(ISD::SRL, DL, MVT::i32, Value,
                                DAG.getConstant(Byte * 8, DL, MVT::i8));
  return DAG.getZExtOrTrunc(Shifted, DL, MVT::i8);
}

static void expandOutputArg(const ISD::OutputArg &Out, SDValue Value,
                            bool ExpandI32, const SDLoc &DL, SelectionDAG &DAG,
                            SmallVectorImpl<ISD::OutputArg> &ExpandedOuts,
                            SmallVectorImpl<SDValue> &ExpandedOutVals) {
  if (!ExpandI32) {
    ExpandedOuts.push_back(Out);
    ExpandedOutVals.push_back(Value);
    return;
  }

  if (Out.VT == MVT::i32) {
    for (unsigned Byte = 0; Byte != 4; ++Byte) {
      ExpandedOuts.emplace_back(Out.Flags, MVT::i8, MVT::i8, Out.IsFixed,
                                Out.OrigArgIndex, Out.PartOffset + Byte);
      ExpandedOutVals.push_back(getI32Byte(Value, Byte, DL, DAG));
    }
    return;
  }

  for (unsigned Byte = 0; Byte != 2; ++Byte) {
    ExpandedOuts.emplace_back(Out.Flags, MVT::i8, MVT::i8, Out.IsFixed,
                              Out.OrigArgIndex, Out.PartOffset + Byte);
    ExpandedOutVals.push_back(getI16Byte(Value, Byte == 0 ? MCS51::sub_lo
                                                           : MCS51::sub_hi,
                                         DL, DAG));
  }
}

static SDValue assembleI32FromBytes(ArrayRef<SDValue> Bytes, const SDLoc &DL,
                                    SelectionDAG &DAG) {
  assert(Bytes.size() == 4 && "expected four bytes for i32 assembly");
  SDValue Lo = buildI16FromBytes(Bytes[0], Bytes[1], DL, DAG);
  SDValue Hi = buildI16FromBytes(Bytes[2], Bytes[3], DL, DAG);
  return DAG.getNode(ISD::BUILD_PAIR, DL, MVT::i32, Lo, Hi);
}

static void collectStackCallArgBytes(const CCValAssign &VA, SDValue Arg,
                                     const SDLoc &DL, SelectionDAG &DAG,
                                     SmallVectorImpl<SDValue> &StackArgsToPush) {
  if (VA.getLocVT() == MVT::i8) {
    StackArgsToPush.insert(StackArgsToPush.begin(),
                           DAG.getZExtOrTrunc(Arg, DL, MVT::i8));
    return;
  }

  if (VA.getLocVT() == MVT::i16) {
    SDValue Lo = getI16Byte(Arg, MCS51::sub_lo, DL, DAG);
    SDValue Hi = getI16Byte(Arg, MCS51::sub_hi, DL, DAG);
    StackArgsToPush.insert(StackArgsToPush.begin(), {Lo, Hi});
    return;
  }

  report_fatal_error("MCS51: unsupported stack call argument type");
}

static SDValue emitStackArgPushes(SDValue Chain,
                                  ArrayRef<SDValue> StackArgsToPush,
                                  const SDLoc &DL, SelectionDAG &DAG) {
  for (SDValue Arg : StackArgsToPush) {
    Chain = DAG.getCopyToReg(Chain, DL, MCS51::B, Arg);
    auto *Push = DAG.getMachineNode(MCS51::PUSH_GR8, DL, MVT::Other,
                                    DAG.getRegister(MCS51::B, MVT::i8), Chain);
    Chain = SDValue(Push, 0);
  }
  return Chain;
}

class CallLoweringState {
public:
  CallLoweringState(SelectionDAG &DAG, const SDLoc &DL, MachineFunction &MF,
                    CallingConv::ID CallConv, bool IsVarArg,
                    const SmallVectorImpl<ISD::InputArg> &Ins,
                    SmallVectorImpl<SDValue> &InVals)
      : DAG(DAG), DL(DL), MF(MF), CallConv(CallConv), IsVarArg(IsVarArg),
        Ins(Ins), InVals(InVals) {}

  SDValue coerceArg(SDValue Arg, const CCValAssign &VA) const {
    return coerceValue(Arg, VA);
  }

  void enqueueArg(SmallVectorImpl<std::pair<MCPhysReg, SDValue>> &RegsToPass,
                  const CCValAssign &VA, SDValue Arg) const {
    if (!VA.isRegLoc())
      report_fatal_error("MCS51: expected register call argument location");

    Arg = coerceValue(Arg, VA);
    if (VA.getLocVT() == MVT::i16 && VA.getLocReg() != MCS51::DPTR) {
      if (Arg.getOpcode() != ISD::BUILD_PAIR)
        report_fatal_error("MCS51: unsupported i16 call argument value");

      RegsToPass.emplace_back(VA.getLocReg(),
                              DAG.getZExtOrTrunc(Arg.getOperand(0), DL, MVT::i8));
      RegsToPass.emplace_back(
          getShadowArgReg(VA.getLocReg()),
          DAG.getZExtOrTrunc(Arg.getOperand(1), DL, MVT::i8));
      return;
    }

    RegsToPass.emplace_back(VA.getLocReg(), Arg);
  }

  SDValue lowerDirectTarget(SDValue Callee, EVT PtrVT) const {
    if (ExternalSymbolSDNode *E = dyn_cast<ExternalSymbolSDNode>(Callee))
      return DAG.getTargetExternalSymbol(E->getSymbol(), PtrVT,
                                         E->getTargetFlags());

    if (GlobalAddressSDNode *G = dyn_cast<GlobalAddressSDNode>(Callee))
      return DAG.getTargetGlobalAddress(G->getGlobal(), DL, PtrVT,
                                        G->getOffset(), G->getTargetFlags());

    report_fatal_error("MCS51: indirect calls not yet supported");
  }

  void copyResults(SDValue &Chain, SDValue &Glue) const {
    SmallVector<CCValAssign, 16> RetLocs;
    CCState RetCCInfo(CallConv, IsVarArg, MF, RetLocs, *DAG.getContext());
    RetCCInfo.AnalyzeCallResult(Ins, RetCC_MCS51);

    for (CCValAssign &VA : RetLocs) {
      if (!VA.isRegLoc())
        report_fatal_error("MCS51: stack return values not yet supported");

      SDValue RetValue =
          DAG.getCopyFromReg(Chain, DL, VA.getLocReg(), VA.getLocVT(), Glue);
      Chain = RetValue.getValue(1);
      Glue = RetValue.getValue(2);
      InVals.push_back(DAG.getZExtOrTrunc(RetValue, DL, VA.getValVT()));
    }
  }

private:
  SDValue coerceValue(SDValue Value, const CCValAssign &VA) const {
    switch (VA.getLocInfo()) {
    case CCValAssign::Full:
      if (Value.getValueType() != VA.getLocVT())
        return DAG.getZExtOrTrunc(Value, DL, VA.getLocVT());
      return Value;
    case CCValAssign::SExt:
      return DAG.getNode(ISD::SIGN_EXTEND, DL, VA.getLocVT(), Value);
    case CCValAssign::ZExt:
      return DAG.getNode(ISD::ZERO_EXTEND, DL, VA.getLocVT(), Value);
    case CCValAssign::AExt:
      return DAG.getNode(ISD::ANY_EXTEND, DL, VA.getLocVT(), Value);
    case CCValAssign::BCvt:
      return DAG.getNode(ISD::BITCAST, DL, VA.getLocVT(), Value);
    default:
      report_fatal_error(
          "MCS51: unsupported argument location info in LowerFormalArguments");
    }
  }

  SelectionDAG &DAG;
  const SDLoc &DL;
  MachineFunction &MF;
  CallingConv::ID CallConv;
  bool IsVarArg;
  const SmallVectorImpl<ISD::InputArg> &Ins;
  SmallVectorImpl<SDValue> &InVals;
};

SDValue MCS51TargetLowering::LowerFormalArguments(
    SDValue Chain, CallingConv::ID CallConv, bool isVarArg,
    const SmallVectorImpl<ISD::InputArg> &Ins, const SDLoc &dl,
    SelectionDAG &DAG, SmallVectorImpl<SDValue> &InVals) const {
  MachineFunction &MF = DAG.getMachineFunction();
  SmallVector<const Argument *, 16> FunctionArgs;
  for (const Argument &Arg : MF.getFunction().args())
    FunctionArgs.push_back(&Arg);

  SmallVector<ISD::InputArg, 16> ExpandedIns;
  for (const ISD::InputArg &In : Ins) {
    const bool ExpandI32 = In.isOrigArg() &&
                           In.getOrigArgIndex() < FunctionArgs.size() &&
                           FunctionArgs[In.getOrigArgIndex()]->getType()->isIntegerTy(32);
    expandInputArg(In, ExpandI32, ExpandedIns);
  }

  SmallVector<CCValAssign, 16> ArgLocs;
  CCState CCInfo(CallConv, isVarArg, MF, ArgLocs, *DAG.getContext());

  if (isVarArg) {
    report_fatal_error(Twine("MCS51: variadic arguments not yet supported (function: ") +
                       MF.getName() + ")");
  }

  if (Ins.empty())
    return Chain;

  CCInfo.AnalyzeFormalArguments(ExpandedIns, CC_MCS51);

  unsigned VAIndex = 0;
  for (const ISD::InputArg &In : Ins) {
    const bool ExpandI32 = In.isOrigArg() &&
                           In.getOrigArgIndex() < FunctionArgs.size() &&
                           FunctionArgs[In.getOrigArgIndex()]->getType()->isIntegerTy(32);
    if (ExpandI32) {
      const unsigned NumBytes = In.VT == MVT::i32 ? 4 : 2;
      SmallVector<SDValue, 4> Bytes;
      for (unsigned Byte = 0; Byte != NumBytes; ++Byte) {
        if (VAIndex == ArgLocs.size())
          report_fatal_error("MCS51: missing expanded i32 argument byte location");
        const CCValAssign &VA = ArgLocs[VAIndex++];
        SDValue PartValue = VA.isRegLoc()
                                ? lowerIncomingRegArg(VA, MF, Chain, dl, DAG)
                                : lowerIncomingStackArg(VA, MF, Chain, dl, DAG);
        Bytes.push_back(DAG.getZExtOrTrunc(PartValue, dl, MVT::i8));
      }

      SDValue ArgValue = NumBytes == 4
                             ? assembleI32FromBytes(Bytes, dl, DAG)
                             : buildI16FromBytes(Bytes[0], Bytes[1], dl, DAG);
      InVals.push_back(DAG.getZExtOrTrunc(ArgValue, dl, In.VT));
      continue;
    }

    if (VAIndex == ArgLocs.size())
      report_fatal_error(
          "MCS51: IR argument count mismatch with calling convention analysis");

    const CCValAssign &VA = ArgLocs[VAIndex++];
    if (In.isOrigArg() && In.getOrigArgIndex() < FunctionArgs.size() &&
        FunctionArgs[In.getOrigArgIndex()]->getType()->isPointerTy() &&
        cast<PointerType>(FunctionArgs[In.getOrigArgIndex()]->getType())
                ->getAddressSpace() == 0 &&
        VA.isRegLoc()) {
      Register VReg = MF.addLiveIn(VA.getLocReg(), &MCS51::GR8RegClass);
      SDValue ArgValue = DAG.getCopyFromReg(Chain, dl, VReg, MVT::i8);
      InVals.push_back(DAG.getZExtOrTrunc(ArgValue, dl, In.VT));
      continue;
    }

    SDValue ArgValue = !VA.isRegLoc()
                           ? lowerIncomingStackArg(VA, MF, Chain, dl, DAG)
                           : (VA.getLocVT() == MVT::i16 &&
                                      VA.getLocReg() != MCS51::DPTR
                                  ? lowerIncomingRegPairArg(VA, MF, Chain, dl,
                                                            DAG)
                                  : lowerIncomingRegArg(VA, MF, Chain, dl, DAG));
    InVals.push_back(DAG.getZExtOrTrunc(ArgValue, dl, In.VT));
  }

  if (VAIndex != ArgLocs.size())
    report_fatal_error("MCS51: unused lowered argument locations remain");

  return Chain;
}

SDValue MCS51TargetLowering::LowerCall(
    CallLoweringInfo &CLI, SmallVectorImpl<SDValue> &InVals) const {
  SelectionDAG &DAG = CLI.DAG;
  SDLoc &DL = CLI.DL;
  SmallVector<ISD::OutputArg, 32> &Outs = CLI.Outs;
  SmallVector<SDValue, 32> &OutVals = CLI.OutVals;
  SmallVector<ISD::InputArg, 32> &Ins = CLI.Ins;
  SDValue Chain = CLI.Chain;
  SDValue Callee = CLI.Callee;
  bool &IsTailCall = CLI.IsTailCall;
  CallingConv::ID CallConv = CLI.CallConv;
  bool IsVarArg = CLI.IsVarArg;

  MachineFunction &MF = DAG.getMachineFunction();
  EVT PtrVT = getPointerTy(DAG.getDataLayout());

  if (IsVarArg)
    report_fatal_error("MCS51: variadic calls not yet supported");

  IsTailCall = false;

  SmallVector<ISD::OutputArg, 32> ExpandedOuts;
  SmallVector<SDValue, 32> ExpandedOutVals;
  for (unsigned I = 0, E = Outs.size(); I != E; ++I) {
    const bool ExpandI32 = Outs[I].OrigArgIndex < CLI.Args.size() &&
                           CLI.Args[Outs[I].OrigArgIndex].Ty &&
                           CLI.Args[Outs[I].OrigArgIndex].Ty->isIntegerTy(32);
    expandOutputArg(Outs[I], OutVals[I], ExpandI32, DL, DAG, ExpandedOuts,
                    ExpandedOutVals);
  }

  SmallVector<CCValAssign, 16> ArgLocs;
  CCState CCInfo(CallConv, IsVarArg, MF, ArgLocs, *DAG.getContext());
  CCInfo.AnalyzeCallOperands(ExpandedOuts, CC_MCS51);

  CallLoweringState CallState(DAG, DL, MF, CallConv, IsVarArg, Ins, InVals);
  const unsigned NumBytes = CCInfo.getStackSize();
  Chain = DAG.getCALLSEQ_START(Chain, 0, 0, DL);

  SmallVector<std::pair<MCPhysReg, SDValue>, 8> RegsToPass;
  SmallVector<SDValue, 8> StackArgsToPush;
  for (unsigned I = 0, E = ArgLocs.size(); I != E; ++I) {
    const CCValAssign &VA = ArgLocs[I];
    SDValue Arg = CallState.coerceArg(ExpandedOutVals[I], VA);
    if (VA.isRegLoc()) {
      CallState.enqueueArg(RegsToPass, VA, ExpandedOutVals[I]);
      continue;
    }

    collectStackCallArgBytes(VA, Arg, DL, DAG, StackArgsToPush);
  }

  Chain = emitStackArgPushes(Chain, StackArgsToPush, DL, DAG);

  SDValue Glue;
  for (const auto &Reg : RegsToPass) {
    Chain = DAG.getCopyToReg(Chain, DL, Reg.first, Reg.second, Glue);
    Glue = Chain.getValue(1);
  }

  const bool IsDirectCall = isa<ExternalSymbolSDNode>(Callee) ||
                            isa<GlobalAddressSDNode>(Callee);
  if (!IsDirectCall) {
    if (usesIndirectTempRegs(RegsToPass))
      report_fatal_error(
          "MCS51: prototype indirect calls do not support arguments in R6/R7 yet");

    auto [LoByte, HiByte] = splitIndirectTargetBytes(Callee, DL, DAG);
    copyIndirectTargetToTempRegs(LoByte, HiByte, Chain, Glue, DL, DAG);
  } else {
    Callee = CallState.lowerDirectTarget(Callee, PtrVT);
  }

  SmallVector<SDValue, 8> Ops;
  Ops.push_back(Chain);
  if (IsDirectCall)
    Ops.push_back(Callee);

  const TargetRegisterInfo *TRI =
      MF.getSubtarget<MCS51Subtarget>().getRegisterInfo();
  if (const uint32_t *Mask = TRI->getCallPreservedMask(MF, CallConv))
    Ops.push_back(DAG.getRegisterMask(Mask));

  for (const auto &Reg : RegsToPass)
    Ops.push_back(DAG.getRegister(Reg.first, Reg.second.getValueType()));

  if (Glue.getNode())
    Ops.push_back(Glue);

  SDVTList NodeTys = DAG.getVTList(MVT::Other, MVT::Glue);
  Chain = DAG.getNode(IsDirectCall ? MCS51ISD::CALL : MCS51ISD::CALL_IND, DL,
                      NodeTys, Ops);
  Glue = Chain.getValue(1);

  if (NumBytes != 0) {
    auto *Adjust = DAG.getMachineNode(
        MCS51::ADJSP_IMM8, DL, MVT::Other,
        DAG.getTargetConstant(-static_cast<int>(NumBytes), DL, MVT::i8), Chain);
    Chain = SDValue(Adjust, 0);
    Glue = SDValue();
  }

  Chain = DAG.getCALLSEQ_END(Chain, DAG.getConstant(0, DL, PtrVT, true),
                             DAG.getConstant(0, DL, PtrVT, true), Glue, DL);
  if (!Ins.empty())
    Glue = Chain.getValue(1);

  CallState.copyResults(Chain, Glue);
  return Chain;
}

bool MCS51TargetLowering::CanLowerReturn(
    CallingConv::ID CallConv, MachineFunction &MF, bool isVarArg,
    const SmallVectorImpl<ISD::OutputArg> &Outs, LLVMContext &Context) const {
  if (MF.getFunction().getReturnType()->isIntegerTy(32))
    return true;

  SmallVector<CCValAssign, 16> RVLocs;
  CCState CCInfo(CallConv, isVarArg, MF, RVLocs, Context);
  return CCInfo.CheckReturn(Outs, RetCC_MCS51);
}

SDValue
MCS51TargetLowering::LowerReturn(SDValue Chain, CallingConv::ID CallConv,
                                 bool isVarArg,
                                 const SmallVectorImpl<ISD::OutputArg> &Outs,
                                 const SmallVectorImpl<SDValue> &OutVals,
                                 const SDLoc &dl, SelectionDAG &DAG) const {
  MachineFunction &MF = DAG.getMachineFunction();
  const bool IsInterrupt = MF.getFunction().hasFnAttribute("interrupt");
  const unsigned RetOpcode =
      IsInterrupt ? MCS51ISD::RETI_GLUE : MCS51ISD::RET_FLAG;
  if (MF.getFunction().getReturnType()->isIntegerTy(32)) {
    SDValue Glue;
    SmallVector<SDValue, 4> RetOps(1, Chain);
    // MCS51: i32 return truncated to i8 in A for SDCC-style main() exit codes.
    SDValue Lo = DAG.getZExtOrTrunc(OutVals.front(), dl, MVT::i8);
    Chain = DAG.getCopyToReg(Chain, dl, MCS51::A, Lo, Glue);
    Glue = Chain.getValue(1);
    RetOps[0] = Chain;
    RetOps.push_back(DAG.getRegister(MCS51::A, MVT::i8));
    RetOps.push_back(Glue);
    return DAG.getNode(RetOpcode, dl, MVT::Other, RetOps);
  }

  SmallVector<CCValAssign, 16> RVLocs;
  CCState CCInfo(CallConv, isVarArg, MF, RVLocs, *DAG.getContext());
  CCInfo.AnalyzeReturn(Outs, RetCC_MCS51);

  SDValue Glue;
  SmallVector<SDValue, 4> RetOps(1, Chain);

  for (unsigned I = 0, E = RVLocs.size(); I != E; ++I) {
    CCValAssign &VA = RVLocs[I];
    if (!VA.isRegLoc())
      report_fatal_error("MCS51: LowerReturn — non-register CC location (memory return not supported)");

    // RetCC_MCS51 maps i16 returns to DPTR, so CopyToReg places the value in
    // the 16-bit return register pair before emitting RET_FLAG.
    SDValue RetVal = OutVals[I];
    if (VA.getLocVT() == MVT::i16 &&
        (RetVal.getOpcode() == ISD::ZERO_EXTEND ||
         RetVal.getOpcode() == ISD::ANY_EXTEND) &&
        RetVal.getOperand(0).getValueType() == MVT::i8) {
      RetVal = buildI16FromBytes(
          DAG.getZExtOrTrunc(RetVal.getOperand(0), dl, MVT::i8),
          DAG.getConstant(0, dl, MVT::i8), dl, DAG);
    }
    Chain = DAG.getCopyToReg(Chain, dl, VA.getLocReg(), RetVal, Glue);
    Glue = Chain.getValue(1);
    RetOps.push_back(DAG.getRegister(VA.getLocReg(), VA.getLocVT()));
  }

  RetOps[0] = Chain;
  if (Glue.getNode())
    RetOps.push_back(Glue);

  return DAG.getNode(RetOpcode, dl, MVT::Other, RetOps);
}

/// Lower a branch conditioned on whether the accumulator is zero or non-zero.
///
/// Copies \p Value into A, then emits \c BRCOND_EQZ (branch-if-A-zero) or
/// \c BRCOND_NEZ (branch-if-A-non-zero) depending on \p BranchIfZero.
///
/// \param Chain        Token-chain input.
/// \param Dest         Branch target basic block.
/// \param Value        The value to test; truncated or zero-extended to i8.
/// \param BranchIfZero If true, branch when A == 0 (SETEQ); otherwise branch
///                     when A != 0 (SETNE).
/// \param DL           Debug location.
/// \param DAG          The selection DAG.
static SDValue lowerBranchOnAccumulator(SDValue Chain, SDValue Dest,
                                        SDValue Value, bool BranchIfZero,
                                        const SDLoc &DL,
                                        SelectionDAG &DAG) {
  if (Value.getValueType() != MVT::i8)
    Value = DAG.getZExtOrTrunc(Value, DL, MVT::i8);

  SDValue Glue;
  Chain = DAG.getCopyToReg(Chain, DL, MCS51::A, Value, Glue);
  Glue = Chain.getValue(1);
  unsigned Opcode = BranchIfZero ? MCS51ISD::BRCOND_EQZ : MCS51ISD::BRCOND_NEZ;
  return DAG.getNode(Opcode, DL, MVT::Other, Chain, Dest, Glue);
}

/// Lower an unsigned compare-and-branch for i8 operands.
///
/// For i8 operands, copies \p LHS into A, emits \c CLR_C, then \c SUBB A,RHS,
/// and appends \p BranchOpcode (\c BRCOND_C or \c BRCOND_NC) gated on the
/// resulting carry flag.
///
/// \note The i16 path in this function is a legacy fallback that is no longer
///       exercised from \c LowerBR_CC; new i16 callers should use
///       \c lowerUnsignedCompareBranch16, which avoids the scheduler hazard
///       caused by the \c CopyToReg+CMP approach.
///
/// \param Chain        Token-chain input.
/// \param Dest         Branch target basic block.
/// \param LHS          Left-hand side of the comparison (i8).
/// \param RHS          Right-hand side of the comparison (i8).
/// \param BranchOpcode \c MCS51ISD::BRCOND_C (branch if LHS < RHS) or
///                     \c MCS51ISD::BRCOND_NC (branch if LHS >= RHS).
/// \param DL           Debug location.
/// \param DAG          The selection DAG.
static SDValue lowerUnsignedCompareBranch(SDValue Chain, SDValue Dest,
                                          SDValue LHS, SDValue RHS,
                                          unsigned BranchOpcode,
                                          const SDLoc &DL,
                                          SelectionDAG &DAG) {
  if (LHS.getValueType() != MVT::i8)
    LHS = DAG.getZExtOrTrunc(LHS, DL, MVT::i8);
  if (RHS.getValueType() != MVT::i8)
    RHS = DAG.getZExtOrTrunc(RHS, DL, MVT::i8);

  SDValue Glue;
  Chain = DAG.getCopyToReg(Chain, DL, MCS51::A, LHS, Glue);
  Glue = Chain.getValue(1);
  Glue = DAG.getNode(MCS51ISD::CLR_C, DL, MVT::Glue, Glue);
  Glue = DAG.getNode(MCS51ISD::CMP, DL, MVT::Glue, RHS, Glue);
  return DAG.getNode(BranchOpcode, DL, MVT::Other, Chain, Dest, Glue);
}

/// Lower a signed compare-and-branch for i8 operands using the PSW N^OV test.
///
/// Copies \p LHS into A, emits \c SUBB A,RHS (which sets the N and OV bits in
/// PSW), then appends \p BranchOpcode (\c BRCOND_SLT or \c BRCOND_NSLT).  The
/// opcode expands post-RA into a PSW-read + XRL + conditional-branch sequence
/// via \c EmitInstrWithCustomInserter.
///
/// \param Chain        Token-chain input.
/// \param Dest         Branch target basic block.
/// \param LHS          Left-hand side of the comparison (i8).
/// \param RHS          Right-hand side of the comparison (i8).
/// \param BranchOpcode \c MCS51ISD::BRCOND_SLT or \c MCS51ISD::BRCOND_NSLT.
/// \param DL           Debug location.
/// \param DAG          The selection DAG.
static SDValue lowerSignedCompareBranch(SDValue Chain, SDValue Dest,
                                        SDValue LHS, SDValue RHS,
                                        unsigned BranchOpcode,
                                        const SDLoc &DL,
                                        SelectionDAG &DAG) {
  if (LHS.getValueType() != MVT::i8)
    LHS = DAG.getZExtOrTrunc(LHS, DL, MVT::i8);
  if (RHS.getValueType() != MVT::i8)
    RHS = DAG.getZExtOrTrunc(RHS, DL, MVT::i8);

  SDValue Glue;
  Chain = DAG.getCopyToReg(Chain, DL, MCS51::A, LHS, Glue);
  Glue = Chain.getValue(1);
  return DAG.getNode(BranchOpcode, DL, MVT::Other, Chain, RHS, Dest, Glue);
}

/// Lower a 16-bit unsigned compare-and-branch into a carry-chained SUBE sequence.
///
/// Emits two \c ISD::SUBE nodes — one for the low byte and one for the high
/// byte — connected by a carry glue chain, then appends \p BranchOpcode
/// (\c BRCOND_C or \c BRCOND_NC) gated on the carry-out of the high-byte
/// subtraction.
///
/// Building the SUBE graph with explicit operands (rather than \c CopyToReg +
/// \c CLR_C + \c CMP) ensures the register allocator sees the data-flow order
/// and cannot hoist the DPH load before the low-byte SUBB.  The prior approach
/// produced a scheduler hazard where \c CopyToReg(A←DPH) was moved before
/// \c CLR_C/SUBB, causing both subtractions to operate on the high byte.
///
/// \param Chain        Token-chain input.
/// \param Dest         Branch target basic block.
/// \param LHS          Left-hand side of the comparison (i16).
/// \param RHS          Right-hand side of the comparison (i16).
/// \param BranchOpcode \c MCS51ISD::BRCOND_C (branch if LHS < RHS) or
///                     \c MCS51ISD::BRCOND_NC (branch if LHS >= RHS).
/// \param DL           Debug location.
/// \param DAG          The selection DAG.
static SDValue lowerUnsignedCompareBranch16(SDValue Chain, SDValue Dest,
                                            SDValue LHS, SDValue RHS,
                                            unsigned BranchOpcode,
                                            const SDLoc &DL,
                                            SelectionDAG &DAG) {
  SDVTList CarryVTs = DAG.getVTList(MVT::i8, MVT::Glue);
  SDValue ClearCarry = DAG.getNode(MCS51ISD::CLR_C, DL, MVT::Glue);
  SDValue Lo = DAG.getNode(ISD::SUBE, DL, CarryVTs,
                           getI16Byte(LHS, MCS51::sub_lo, DL, DAG),
                           getI16Byte(RHS, MCS51::sub_lo, DL, DAG), ClearCarry);
  SDValue Hi = DAG.getNode(ISD::SUBE, DL, CarryVTs,
                           getI16Byte(LHS, MCS51::sub_hi, DL, DAG),
                           getI16Byte(RHS, MCS51::sub_hi, DL, DAG),
                           Lo.getValue(1));
  return DAG.getNode(BranchOpcode, DL, MVT::Other, Chain, Dest,
                     Hi.getValue(1));
}

/// Map a signed \c ISD::CondCode to the corresponding MCS51 branch opcode.
///
/// \c SETGT and \c SETLE are normalised by swapping \p LHS and \p RHS to
/// reduce to the \c SETLT / \c SETGE cases, keeping the variable operand in
/// the accumulator.
///
/// \returns The \c MCS51ISD branch opcode, or \c std::nullopt if \p CC is not
///          a signed ordering predicate handled by this backend.
static std::optional<unsigned> getSignedBranchOpcode(ISD::CondCode CC,
                                                     SDValue &LHS,
                                                     SDValue &RHS) {
  switch (CC) {
  case ISD::SETLT:
    return MCS51ISD::BRCOND_SLT;
  case ISD::SETGT:
    std::swap(LHS, RHS);
    return MCS51ISD::BRCOND_SLT;
  case ISD::SETGE:
    return MCS51ISD::BRCOND_NSLT;
  case ISD::SETLE:
    std::swap(LHS, RHS);
    return MCS51ISD::BRCOND_NSLT;
  default:
    return std::nullopt;
  }
}

/// Map an unsigned \c ISD::CondCode to the corresponding MCS51 branch opcode.
///
/// \c SETUGT and \c SETULE are normalised by swapping \p LHS and \p RHS so
/// that the variable operand always lands in the accumulator (A) and any
/// constant can be matched as an immediate in the \c SUBB_A_IMM8 pattern.
/// (For i16, \c LowerBR_CC rewrites these to \c SETULT(x, k+1) instead of
/// swapping, to keep the constant in SUBE's RHS position.)
///
/// \returns The \c MCS51ISD branch opcode, or \c std::nullopt if \p CC is not
///          an unsigned ordering predicate handled by this backend.
static std::optional<unsigned> getUnsignedBranchOpcode(ISD::CondCode CC,
                                                       SDValue &LHS,
                                                       SDValue &RHS) {
  switch (CC) {
  case ISD::SETULT:
    return MCS51ISD::BRCOND_C;
  case ISD::SETUGE:
    return MCS51ISD::BRCOND_NC;
  case ISD::SETUGT:
    std::swap(LHS, RHS);
    return MCS51ISD::BRCOND_C;
  case ISD::SETULE:
    std::swap(LHS, RHS);
    return MCS51ISD::BRCOND_NC;
  default:
    return std::nullopt;
  }
}

static SDValue lowerGlobalAddressOperand(SDValue Ptr, const SDLoc &DL,
                                         SelectionDAG &DAG) {
  if (auto *GA = dyn_cast<GlobalAddressSDNode>(Ptr))
    return DAG.getTargetGlobalAddress(GA->getGlobal(), DL, MVT::i16,
                                      GA->getOffset(), GA->getTargetFlags());

  if (Ptr.getOpcode() == ISD::TargetGlobalAddress)
    return Ptr;

  return SDValue();
}

static std::pair<SDValue, SDValue> lowerMemoryPointer(SDValue Chain, SDValue Ptr,
                                                      const SDLoc &DL,
                                                      SelectionDAG &DAG) {
  if (SDValue GlobalPtr = lowerGlobalAddressOperand(Ptr, DL, DAG)) {
    SDValue Dptr = SDValue(
        DAG.getMachineNode(MCS51::MOV_DPTR_IMM16, DL, MVT::i16, GlobalPtr), 0);
    return {Chain, Dptr};
  }

  if (Ptr.getValueType() != MVT::i16)
    Ptr = DAG.getZExtOrTrunc(Ptr, DL, MVT::i16);

  if (const auto *CN = dyn_cast<ConstantSDNode>(Ptr)) {
    SDValue Imm = DAG.getTargetConstant(CN->getZExtValue(), DL, MVT::i16);
    SDValue Dptr = SDValue(
        DAG.getMachineNode(MCS51::MOV_DPTR_IMM16, DL, MVT::i16, Imm), 0);
    return {Chain, Dptr};
  }

  Chain = DAG.getCopyToReg(Chain, DL, MCS51::DPTR, Ptr);
  return {Chain, DAG.getRegister(MCS51::DPTR, MVT::i16)};
}

static SDValue lowerXDataLoad(SDValue Op, SelectionDAG &DAG) {
  auto *LD = cast<LoadSDNode>(Op);
  const bool IsGlobal = isa<GlobalAddressSDNode>(LD->getBasePtr()) ||
                        LD->getBasePtr().getOpcode() == ISD::TargetGlobalAddress;
  if ((!IsGlobal && LD->getAddressSpace() != 2) || LD->getMemoryVT() != MVT::i8 ||
      LD->getExtensionType() != ISD::NON_EXTLOAD)
    return SDValue();

  SDLoc DL(Op);
  auto [Chain, Dptr] = lowerMemoryPointer(LD->getChain(), LD->getBasePtr(), DL, DAG);
  auto *Load = DAG.getMachineNode(MCS51::MOVX_A_DPTR, DL,
                                  DAG.getVTList(MVT::i8, MVT::Other),
                                  {Dptr, Chain});
  DAG.setNodeMemRefs(cast<MachineSDNode>(Load), {LD->getMemOperand()});
  return DAG.getMergeValues({SDValue(Load, 0), SDValue(Load, 1)}, DL);
}

static SDValue lowerXDataStore(SDValue Op, SelectionDAG &DAG) {
  auto *ST = cast<StoreSDNode>(Op);
  const bool IsGlobal = isa<GlobalAddressSDNode>(ST->getBasePtr()) ||
                        ST->getBasePtr().getOpcode() == ISD::TargetGlobalAddress;
  if ((!IsGlobal && ST->getAddressSpace() != 2) || ST->getMemoryVT() != MVT::i8 ||
      ST->isTruncatingStore())
    return SDValue();

  SDLoc DL(Op);
  SDValue Value = ST->getValue();
  if (Value.getValueType() != MVT::i8)
    Value = DAG.getZExtOrTrunc(Value, DL, MVT::i8);

  SDValue Chain = DAG.getCopyToReg(ST->getChain(), DL, MCS51::A, Value);
  auto [PtrChain, Dptr] = lowerMemoryPointer(Chain, ST->getBasePtr(), DL, DAG);
  auto *Store = DAG.getMachineNode(MCS51::MOVX_DPTR_A, DL, MVT::Other,
                                   {Dptr, DAG.getRegister(MCS51::A, MVT::i8),
                                    PtrChain});
  DAG.setNodeMemRefs(cast<MachineSDNode>(Store), {ST->getMemOperand()});
  return SDValue(Store, 0);
}

static SDValue getI16Byte(SDValue Value, unsigned SubReg, const SDLoc &DL,
                          SelectionDAG &DAG) {
  if (const auto *CN = dyn_cast<ConstantSDNode>(Value)) {
    const uint16_t Bits = static_cast<uint16_t>(CN->getZExtValue());
    const uint8_t Byte = SubReg == MCS51::sub_lo ? Bits & 0xff : Bits >> 8;
    return DAG.getConstant(Byte, DL, MVT::i8);
  }

  return DAG.getTargetExtractSubreg(SubReg, DL, MVT::i8, Value);
}

static SDValue buildI16FromBytes(SDValue Lo, SDValue Hi, const SDLoc &DL,
                                 SelectionDAG &DAG) {
  SDNode *Undef = DAG.getMachineNode(TargetOpcode::IMPLICIT_DEF, DL, MVT::i16);
  SDValue Pair =
      DAG.getTargetInsertSubreg(MCS51::sub_lo, DL, MVT::i16, SDValue(Undef, 0),
                                Lo);
  return DAG.getTargetInsertSubreg(MCS51::sub_hi, DL, MVT::i16, Pair, Hi);
}

static SDValue lowerI16LibCall(SDValue Op, SelectionDAG &DAG,
                               RTLIB::Libcall LC) {
  SDLoc DL(Op);
  TargetLowering::MakeLibCallOptions CallOptions;
  SDValue Args[] = {Op.getOperand(0), Op.getOperand(1)};
  // ISD arithmetic nodes are chainless; use the libcall's output chain to
  // anchor scheduling.
  auto [Result, Chain] = DAG.getTargetLoweringInfo().makeLibCall(
      DAG, LC, MVT::i16, Args, CallOptions, DL);
  DAG.setRoot(Chain);
  return Result;
}

static SDValue lowerI16LibCallOp(SDValue Op, SelectionDAG &DAG) {
  if (Op.getValueType() != MVT::i16)
    return SDValue();

  static constexpr struct {
    unsigned Opcode;
    RTLIB::Libcall Libcall;
  } LibCalls[] = {
      {ISD::MUL, RTLIB::MUL_I16},   {ISD::SDIV, RTLIB::SDIV_I16},
      {ISD::SREM, RTLIB::SREM_I16}, {ISD::UDIV, RTLIB::UDIV_I16},
      {ISD::UREM, RTLIB::UREM_I16}, {ISD::SHL, RTLIB::SHL_I16},
      {ISD::SRL, RTLIB::SRL_I16},   {ISD::SRA, RTLIB::SRA_I16},
  };

  for (const auto &Entry : LibCalls)
    if (Op.getOpcode() == Entry.Opcode)
      return lowerI16LibCall(Op, DAG, Entry.Libcall);

  return SDValue();
}

static SDValue lowerI16AddSub(SDValue Op, SelectionDAG &DAG, bool IsAdd) {
  SDLoc DL(Op);
  SDValue LHS = Op.getOperand(0);
  SDValue RHS = Op.getOperand(1);
  SDValue LoLHS = getI16Byte(LHS, MCS51::sub_lo, DL, DAG);
  SDValue HiLHS = getI16Byte(LHS, MCS51::sub_hi, DL, DAG);
  SDValue LoRHS = getI16Byte(RHS, MCS51::sub_lo, DL, DAG);
  SDValue HiRHS = getI16Byte(RHS, MCS51::sub_hi, DL, DAG);
  SDVTList CarryVTs = DAG.getVTList(MVT::i8, MVT::Glue);

  if (IsAdd) {
    SDValue Lo = DAG.getNode(ISD::ADDC, DL, CarryVTs, LoLHS, LoRHS);
    SDValue Hi = DAG.getNode(ISD::ADDE, DL, CarryVTs, HiLHS, HiRHS,
                             Lo.getValue(1));
    return buildI16FromBytes(Lo, Hi, DL, DAG);
  }

  SDValue ClearCarry = DAG.getNode(MCS51ISD::CLR_C, DL, MVT::Glue);
  SDValue Lo = DAG.getNode(ISD::SUBE, DL, CarryVTs, LoLHS, LoRHS, ClearCarry);
  SDValue Hi = DAG.getNode(ISD::SUBE, DL, CarryVTs, HiLHS, HiRHS,
                           Lo.getValue(1));
  return buildI16FromBytes(Lo, Hi, DL, DAG);
}

SDValue MCS51TargetLowering::LowerGlobalAddress(SDValue Op,
                                                 SelectionDAG &DAG) const {
  auto *GA = cast<GlobalAddressSDNode>(Op);
  SDLoc DL(Op);
  return DAG.getTargetGlobalAddress(GA->getGlobal(), DL, MVT::i16,
                                    GA->getOffset(), GA->getTargetFlags());
}

SDValue MCS51TargetLowering::LowerBR(SDValue Op, SelectionDAG &DAG) const {
  return DAG.getNode(MCS51ISD::BR, SDLoc(Op), MVT::Other, Op.getOperand(0),
                     Op.getOperand(1));
}

SDValue MCS51TargetLowering::LowerBRIND(SDValue Op,
                                        SelectionDAG &DAG) const {
  SDLoc DL(Op);
  SDValue Chain = Op.getOperand(0);
  SDValue Target = Op.getOperand(1);
  SDValue Glue;
  auto [LoByte, HiByte] = splitIndirectTargetBytes(Target, DL, DAG);
  copyIndirectTargetToTempRegs(LoByte, HiByte, Chain, Glue, DL, DAG);
  return DAG.getNode(MCS51ISD::BRIND, DL, MVT::Other, Chain);
}

SDValue MCS51TargetLowering::LowerBRCOND(SDValue Op,
                                         SelectionDAG &DAG) const {
  SDValue Chain = Op.getOperand(0);
  SDValue Cond = Op.getOperand(1);
  SDValue Dest = Op.getOperand(2);
  SDLoc DL(Op);

  if (Cond.getOpcode() == ISD::SETCC) {
    SDValue BRCCOps[] = {Chain, Cond.getOperand(2), Cond.getOperand(0),
                         Cond.getOperand(1), Dest};
    return LowerBR_CC(DAG.getNode(ISD::BR_CC, DL, MVT::Other, BRCCOps), DAG);
  }

  return lowerBranchOnAccumulator(Chain, Dest, Cond, /*BranchIfZero=*/false, DL,
                                  DAG);
}

/// Lower an \c ISD::BR_CC node to a target-specific compare-and-branch sequence.
///
/// Dispatch table:
///   - eq / ne (i8 only): XOR-then-JZ/JNZ via \c lowerBranchOnAccumulator.
///   - Unsigned i8  (ult/uge/ugt/ule): CLR_C + SUBB + JC/JNC.
///   - Unsigned i16 (ult/uge/ugt/ule): carry-chained SUBE (lo then hi) +
///     JC/JNC via \c lowerUnsignedCompareBranch16.  \c SETUGT/SETULE against a
///     constant k < 0xFFFF are rewritten to \c SETULT(x, k+1) so the variable
///     stays in A rather than placing a constant in SUBE's LHS slot.
///   - Signed i8 (slt/sgt/sle/sge): PSW N^OV test via custom inserter
///     (\c EmitInstrWithCustomInserter).
///
/// \note i16 eq/ne and signed i16 comparisons are not yet implemented and will
///       invoke \c report_fatal_error.
SDValue MCS51TargetLowering::LowerBR_CC(SDValue Op,
                                        SelectionDAG &DAG) const {
  SDValue Chain = Op.getOperand(0);
  ISD::CondCode CC = cast<CondCodeSDNode>(Op.getOperand(1))->get();
  SDValue LHS = Op.getOperand(2);
  SDValue RHS = Op.getOperand(3);
  SDValue Dest = Op.getOperand(4);
  SDLoc DL(Op);

  if (LHS.getValueType() != RHS.getValueType())
    report_fatal_error("MCS51: mismatched BR_CC operand sizes");

  if (LHS.getValueType() != MVT::i8 && LHS.getValueType() != MVT::i16)
    report_fatal_error("MCS51: only i8/i16 BR_CC are currently supported");

  if (CC == ISD::SETEQ || CC == ISD::SETNE) {
    if (LHS.getValueType() != MVT::i8)
      report_fatal_error("MCS51: i16 eq/ne BR_CC is not yet supported");
    const bool BranchIfZero = CC == ISD::SETEQ;
    const SDValue CompareValue = isNullConstant(RHS)
                                     ? LHS
                                     : DAG.getNode(ISD::XOR, DL, MVT::i8, LHS,
                                                   RHS);
    return lowerBranchOnAccumulator(Chain, Dest, CompareValue, BranchIfZero,
                                    DL, DAG);
  }

  if (LHS.getValueType() == MVT::i16) {
    // Normalise conditions that require a swapped operand to avoid placing
    // a constant in SUBE's LHS position where it cannot be matched as an
    // i8 immediate in the SUBB_A_IMM8 pattern.
    //
    // SETULE(x, k) ≡ SETULT(x, k+1): carry set when x < k+1 ≡ x ≤ k.
    // SETUGT(x, k) ≡ SETUGE(x, k+1): no carry when x ≥ k+1 ≡ x > k.
    //
    // These rewrites keep the variable in A and the constant as an immediate
    // in SUBE's RHS so SUBB_A_IMM8 can pattern-match it.  Note that
    // DAGCombiner already converts explicit SETUGT to SETULT(k+1) for the
    // "branch taken" case, but SETUGT from an inverted SETULE target must be
    // handled here with SETUGE so that the branch direction is preserved.
    if (CC == ISD::SETULE || CC == ISD::SETUGT) {
      if (auto *C = dyn_cast<ConstantSDNode>(RHS)) {
        const uint64_t K = C->getZExtValue();
        if (K < 0xFFFF) {
          RHS = DAG.getConstant(K + 1, DL, MVT::i16);
          CC = (CC == ISD::SETULE) ? ISD::SETULT : ISD::SETUGE;
        } else {
          // k == 0xFFFF:
          // SETULE(x, 0xFFFF) is always true  → unconditional branch.
          // SETUGT(x, 0xFFFF) is always false → fall through (no-op).
          if (CC == ISD::SETULE)
            return DAG.getNode(ISD::BR, DL, MVT::Other, Chain, Dest);
          return Chain;
        }
      }
    }

    if (std::optional<unsigned> BranchOpcode =
            getUnsignedBranchOpcode(CC, LHS, RHS))
      return lowerUnsignedCompareBranch16(Chain, Dest, LHS, RHS, *BranchOpcode,
                                          DL, DAG);

    report_fatal_error(
        "MCS51: i16 BR_CC currently supports only unsigned comparisons");
  }

  if (std::optional<unsigned> BranchOpcode =
          getSignedBranchOpcode(CC, LHS, RHS))
    return lowerSignedCompareBranch(Chain, Dest, LHS, RHS, *BranchOpcode, DL,
                                    DAG);

  if (std::optional<unsigned> BranchOpcode =
          getUnsignedBranchOpcode(CC, LHS, RHS))
    return lowerUnsignedCompareBranch(Chain, Dest, LHS, RHS, *BranchOpcode, DL,
                                      DAG);

  report_fatal_error("MCS51: unsupported BR_CC condition");
}

MachineBasicBlock *
MCS51TargetLowering::EmitInstrWithCustomInserter(MachineInstr &MI,
                                                 MachineBasicBlock *MBB) const {
  constexpr uint8_t PSWOverflowBit = 0xD2;
  constexpr uint8_t AccSignBit = 0xE7;

  switch (MI.getOpcode()) {
  case MCS51::BRCOND_SLT_IMM8:
  case MCS51::BRCOND_SLT_REG:
  case MCS51::BRCOND_NSLT_IMM8:
  case MCS51::BRCOND_NSLT_REG:
    break;
  default:
    return TargetLowering::EmitInstrWithCustomInserter(MI, MBB);
  }

  MachineFunction *MF = MBB->getParent();
  const TargetInstrInfo &TII = *MF->getSubtarget().getInstrInfo();
  const BasicBlock *LLVMBB = MBB->getBasicBlock();
  const DebugLoc DL = MI.getDebugLoc();
  const bool BranchIfLess = MI.getOpcode() == MCS51::BRCOND_SLT_IMM8 ||
                            MI.getOpcode() == MCS51::BRCOND_SLT_REG;
  const bool RHSIsImm = MI.getOpcode() == MCS51::BRCOND_SLT_IMM8 ||
                        MI.getOpcode() == MCS51::BRCOND_NSLT_IMM8;
  MachineBasicBlock *DestBB = MI.getOperand(1).getMBB();
  MachineFunction::iterator InsertIt = std::next(MBB->getIterator());
  MachineBasicBlock *OverflowBB = MF->CreateMachineBasicBlock(LLVMBB);
  MachineBasicBlock *FalseBB = MF->CreateMachineBasicBlock(LLVMBB);
  MF->insert(InsertIt, OverflowBB);
  MF->insert(InsertIt, FalseBB);

  FalseBB->splice(FalseBB->begin(), MBB,
                  std::next(MachineBasicBlock::iterator(MI)), MBB->end());
  FalseBB->transferSuccessorsAndUpdatePHIs(MBB);
  if ((FalseBB->empty() || !FalseBB->back().isTerminator()) &&
      FalseBB->succ_empty()) {
    MachineFunction::iterator NextIt = std::next(FalseBB->getIterator());
    if (NextIt != MF->end())
      FalseBB->addSuccessor(&*NextIt);
  }

  OverflowBB->addLiveIn(MCS51::A);
  OverflowBB->addLiveIn(MCS51::PSW);

  BuildMI(*MBB, MI, DL, TII.get(MCS51::CLR_C));
  auto Subb = BuildMI(*MBB, MI, DL,
                      TII.get(RHSIsImm ? MCS51::SUBB_A_IMM8 : MCS51::SUBB_A_REG),
                      MCS51::A)
                  .addReg(MCS51::A);
  if (RHSIsImm)
    Subb.addImm(MI.getOperand(0).getImm());
  else
    Subb.addReg(MI.getOperand(0).getReg(), getKillRegState(MI.getOperand(0).isKill()));

  BuildMI(*MBB, MI, DL, TII.get(MCS51::JB_BIT))
      .addImm(PSWOverflowBit)
      .addMBB(OverflowBB)
      .addReg(MCS51::PSW, RegState::Implicit);
  BuildMI(*MBB, MI, DL,
          TII.get(BranchIfLess ? MCS51::JB_BIT : MCS51::JNB_BIT))
      .addImm(AccSignBit)
      .addMBB(DestBB)
      .addReg(MCS51::A, RegState::Implicit);
  BuildMI(*MBB, MI, DL, TII.get(MCS51::LJMP)).addMBB(FalseBB);

  BuildMI(*OverflowBB, OverflowBB->end(), DL,
          TII.get(BranchIfLess ? MCS51::JNB_BIT : MCS51::JB_BIT))
      .addImm(AccSignBit)
      .addMBB(DestBB)
      .addReg(MCS51::A, RegState::Implicit);
  BuildMI(*OverflowBB, OverflowBB->end(), DL, TII.get(MCS51::LJMP))
      .addMBB(FalseBB);

  MBB->addSuccessor(OverflowBB);
  MBB->addSuccessor(DestBB);
  MBB->addSuccessor(FalseBB);
  OverflowBB->addSuccessor(DestBB);
  OverflowBB->addSuccessor(FalseBB);

  MI.eraseFromParent();
  return FalseBB;
}

static SDValue lowerTruncateOp(SDValue Op, SelectionDAG &DAG) {
  SDValue Value = Op.getOperand(0);
  if (Value.getValueType() == MVT::i16)
    return getI16Byte(Value, MCS51::sub_lo, SDLoc(Op), DAG);
  if (Value.getValueType() == MVT::i32)
    return getI32Byte(Value, 0, SDLoc(Op), DAG);
  return SDValue();
}

SDValue MCS51TargetLowering::LowerZERO_EXTEND(SDValue Op,
                                              SelectionDAG &DAG) const {
  SDLoc DL(Op);
  SDValue Value = Op.getOperand(0);

  if (Value.getValueType() != MVT::i8 || Op.getValueType() != MVT::i16)
    return SDValue();

  if (Value.getOpcode() == ISD::CopyFromReg) {
    Register SrcReg = cast<RegisterSDNode>(Value.getOperand(1))->getReg();
    MachineRegisterInfo &MRI = DAG.getMachineFunction().getRegInfo();
    if (SrcReg.isVirtual())
      SrcReg = MRI.getLiveInPhysReg(SrcReg);
    if (SrcReg == MCS51::R0 || SrcReg == MCS51::R1)
      return SDValue();
  }

  SDValue Zero = DAG.getConstant(0, DL, MVT::i8);
  return buildI16FromBytes(Value, Zero, DL, DAG);
}

SDValue MCS51TargetLowering::LowerOperation(SDValue Op,
                                            SelectionDAG &DAG) const {
  if (SDValue LibCall = lowerI16LibCallOp(Op, DAG))
    return LibCall;

  switch (Op.getOpcode()) {
  case ISD::LOAD:
    return lowerXDataLoad(Op, DAG);
  case ISD::STORE:
    return lowerXDataStore(Op, DAG);
  case ISD::GlobalAddress:
    return LowerGlobalAddress(Op, DAG);
  case ISD::ADD:
    return Op.getValueType() == MVT::i16
               ? lowerI16AddSub(Op, DAG, /*IsAdd=*/true)
               : SDValue();
  case ISD::SUB:
    return Op.getValueType() == MVT::i16
               ? lowerI16AddSub(Op, DAG, /*IsAdd=*/false)
               : SDValue();
  case ISD::ZERO_EXTEND:
  case ISD::ANY_EXTEND:
    return LowerZERO_EXTEND(Op, DAG);
  case ISD::TRUNCATE:
    return lowerTruncateOp(Op, DAG);
  case ISD::BR:
    return LowerBR(Op, DAG);
  case ISD::BRIND:
    return LowerBRIND(Op, DAG);
  case ISD::BRCOND:
    return LowerBRCOND(Op, DAG);
  case ISD::BR_CC:
    return LowerBR_CC(Op, DAG);
  default:
    return SDValue();
  }
}

} // namespace llvm
