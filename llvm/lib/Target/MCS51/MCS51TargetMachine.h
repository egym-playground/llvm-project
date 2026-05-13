#ifndef LLVM_LIB_TARGET_MCS51_MCS51TARGETMACHINE_H
#define LLVM_LIB_TARGET_MCS51_MCS51TARGETMACHINE_H

#include "MCS51Subtarget.h"
#include "llvm/Target/TargetMachine.h"
#include <optional>

namespace llvm {
class MCS51TargetMachine : public LLVMTargetMachine {
  std::unique_ptr<TargetLoweringObjectFile> TLOF;
  MCS51Subtarget Subtarget;

public:
  MCS51TargetMachine(const Target &T, const Triple &TT, StringRef CPU,
                     StringRef FS, const TargetOptions &Options,
                     std::optional<Reloc::Model> RM,
                     std::optional<CodeModel::Model> CM, CodeGenOptLevel OL,
                     bool JIT);

  const MCS51Subtarget *getSubtargetImpl() const { return &Subtarget; }
  const MCS51Subtarget *getSubtargetImpl(const Function &) const override {
    return &Subtarget;
  }

  TargetPassConfig *createPassConfig(PassManagerBase &PM) override;
  TargetLoweringObjectFile *getObjFileLowering() const override {
    return TLOF.get();
  }
};
} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCS51TARGETMACHINE_H
