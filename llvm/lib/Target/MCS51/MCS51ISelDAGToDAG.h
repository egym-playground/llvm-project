#ifndef LLVM_LIB_TARGET_MCS51_MCS51ISELDAGTODAG_H
#define LLVM_LIB_TARGET_MCS51_MCS51ISELDAGTODAG_H

#include "MCS51ISelLowering.h"
#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/CodeGen/SelectionDAGISel.h"

namespace llvm {

class MCS51TargetMachine;

class MCS51DAGToDAGISel : public SelectionDAGISel {
public:
  MCS51DAGToDAGISel() = delete;
  MCS51DAGToDAGISel(MCS51TargetMachine &TM, CodeGenOptLevel OptLevel);

  void Select(SDNode *N) override;

private:
  bool selectFrameLoad(SDNode *N);
  bool selectFrameStore(SDNode *N);
  bool selectDirectLoad(SDNode *N);
  bool selectDirectStore(SDNode *N);

#include "MCS51GenDAGISel.inc"
};

FunctionPass *createMCS51ISelDag(MCS51TargetMachine &TM);

} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCS51ISELDAGTODAG_H
