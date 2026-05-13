#include "MCS51ISelDAGToDAG.h"

#include "MCS51TargetMachine.h"
#include "llvm/CodeGen/MachineMemOperand.h"
#include "llvm/CodeGen/SelectionDAGNodes.h"
#include <memory>

#define DEBUG_TYPE "mcs51-isel"
#define PASS_NAME "MCS51 DAG->DAG Instruction Selection"

using namespace llvm;

namespace {

class MCS51DAGToDAGISelLegacy : public SelectionDAGISelLegacy {
public:
  static char ID;

  explicit MCS51DAGToDAGISelLegacy(MCS51TargetMachine &TM)
      : SelectionDAGISelLegacy(
            ID, std::make_unique<MCS51DAGToDAGISel>(TM, TM.getOptLevel())) {}
};

} // namespace

char MCS51DAGToDAGISelLegacy::ID = 0;

MCS51DAGToDAGISel::MCS51DAGToDAGISel(MCS51TargetMachine &TM,
                                     CodeGenOptLevel OptLevel)
    : SelectionDAGISel(TM, OptLevel) {}

static bool getDirectAddr(SDValue BasePtr, uint8_t &Addr) {
  if (auto *CN = dyn_cast<ConstantSDNode>(BasePtr)) {
    if (!CN->getAPIntValue().ule(0xff))
      return false;

    Addr = static_cast<uint8_t>(CN->getZExtValue());
    return true;
  }

  if (!BasePtr.isMachineOpcode() ||
      BasePtr.getMachineOpcode() != MCS51::MOV_DPTR_IMM16)
    return false;

  auto *CN = dyn_cast<ConstantSDNode>(BasePtr.getOperand(0));
  if (!CN || !CN->getAPIntValue().ule(0xff))
    return false;

  Addr = static_cast<uint8_t>(CN->getZExtValue());
  return true;
}

bool MCS51DAGToDAGISel::selectFrameLoad(SDNode *N) {
  auto *LD = dyn_cast<LoadSDNode>(N);
  if (!LD)
    return false;

  auto *FIN = dyn_cast<FrameIndexSDNode>(LD->getBasePtr());
  if (!FIN)
    return false;
  SDLoc DL(N);
  SDValue TFI = CurDAG->getTargetFrameIndex(FIN->getIndex(), MVT::i16);

  if (LD->getMemoryVT() == MVT::i16) {
    auto *ResNode = CurDAG->getMachineNode(MCS51::LD_GR16_FI, DL, MVT::i16,
                                           MVT::Other, TFI, LD->getChain());
    CurDAG->setNodeMemRefs(cast<MachineSDNode>(ResNode), {LD->getMemOperand()});
    ReplaceUses(SDValue(N, 0), SDValue(ResNode, 0));
    ReplaceUses(SDValue(N, 1), SDValue(ResNode, 1));
    CurDAG->RemoveDeadNode(N);
    return true;
  }

  if (LD->getMemoryVT() != MVT::i8)
    report_fatal_error("MCS51: only i8/i16 frame-index loads are supported");

  auto *ResNode = CurDAG->getMachineNode(MCS51::LD_A_FI, DL, MVT::i8,
                                         MVT::Other, TFI, LD->getChain());
  CurDAG->setNodeMemRefs(cast<MachineSDNode>(ResNode), {LD->getMemOperand()});
  ReplaceUses(SDValue(N, 0), SDValue(ResNode, 0));
  ReplaceUses(SDValue(N, 1), SDValue(ResNode, 1));
  CurDAG->RemoveDeadNode(N);
  return true;
}

bool MCS51DAGToDAGISel::selectFrameStore(SDNode *N) {
  auto *ST = dyn_cast<StoreSDNode>(N);
  if (!ST)
    return false;

  auto *FIN = dyn_cast<FrameIndexSDNode>(ST->getBasePtr());
  if (!FIN)
    return false;
  SDLoc DL(N);
  SDValue TFI = CurDAG->getTargetFrameIndex(FIN->getIndex(), MVT::i16);

  if (ST->getMemoryVT() == MVT::i16) {
    auto *ResNode = CurDAG->getMachineNode(MCS51::ST_FI_GR16, DL, MVT::Other,
                                           TFI, ST->getValue(), ST->getChain());
    CurDAG->setNodeMemRefs(cast<MachineSDNode>(ResNode), {ST->getMemOperand()});
    ReplaceUses(SDValue(N, 0), SDValue(ResNode, 0));
    CurDAG->RemoveDeadNode(N);
    return true;
  }

  if (ST->getMemoryVT() != MVT::i8)
    report_fatal_error("MCS51: only i8/i16 frame-index stores are supported");

  auto *ResNode = CurDAG->getMachineNode(MCS51::ST_FI_A, DL, MVT::Other, TFI,
                                         ST->getValue(), ST->getChain());
  CurDAG->setNodeMemRefs(cast<MachineSDNode>(ResNode), {ST->getMemOperand()});
  ReplaceUses(SDValue(N, 0), SDValue(ResNode, 0));
  CurDAG->RemoveDeadNode(N);
  return true;
}

bool MCS51DAGToDAGISel::selectDirectLoad(SDNode *N) {
  auto *LD = dyn_cast<LoadSDNode>(N);
  if (!LD)
    return false;
  if (LD->getMemoryVT() != MVT::i8)
    return false;

  uint8_t Addr;
  if (!getDirectAddr(LD->getBasePtr(), Addr))
    return false;

  SDLoc DL(N);
  SDValue TAddr = CurDAG->getTargetConstant(Addr, DL, MVT::i8);
  auto *ResNode = CurDAG->getMachineNode(MCS51::MOV_A_DIR, DL, MVT::i8,
                                         MVT::Other, TAddr, LD->getChain());
  CurDAG->setNodeMemRefs(cast<MachineSDNode>(ResNode), {LD->getMemOperand()});
  ReplaceUses(SDValue(N, 0), SDValue(ResNode, 0));
  ReplaceUses(SDValue(N, 1), SDValue(ResNode, 1));
  CurDAG->RemoveDeadNode(N);
  return true;
}

bool MCS51DAGToDAGISel::selectDirectStore(SDNode *N) {
  auto *ST = dyn_cast<StoreSDNode>(N);
  if (!ST)
    return false;
  if (ST->getMemoryVT() != MVT::i8)
    return false;

  uint8_t Addr;
  if (!getDirectAddr(ST->getBasePtr(), Addr))
    return false;

  SDLoc DL(N);
  SDValue TAddr = CurDAG->getTargetConstant(Addr, DL, MVT::i8);
  auto *ResNode = CurDAG->getMachineNode(MCS51::MOV_DIR_A, DL, MVT::Other,
                                         TAddr, ST->getValue(), ST->getChain());
  CurDAG->setNodeMemRefs(cast<MachineSDNode>(ResNode), {ST->getMemOperand()});
  ReplaceUses(SDValue(N, 0), SDValue(ResNode, 0));
  CurDAG->RemoveDeadNode(N);
  return true;
}


void MCS51DAGToDAGISel::Select(SDNode *N) {
  if (N->isMachineOpcode()) {
    N->setNodeId(-1);
    return;
  }

  if (selectFrameLoad(N) || selectFrameStore(N) || selectDirectLoad(N) ||
      selectDirectStore(N))
    return;

  SDLoc DL(N);

  if (N->getOpcode() == ISD::Constant && N->getSimpleValueType(0) == MVT::i16) {
    const auto *CN = cast<ConstantSDNode>(N);
    ReplaceNode(
        N, CurDAG->getMachineNode(MCS51::MOV_DPTR_IMM16, DL, MVT::i16,
                                  CurDAG->getTargetConstant(CN->getSExtValue(),
                                                            DL, MVT::i16)));
    return;
  }

  SelectCode(N);
}

FunctionPass *llvm::createMCS51ISelDag(MCS51TargetMachine &TM) {
  return new MCS51DAGToDAGISelLegacy(TM);
}
