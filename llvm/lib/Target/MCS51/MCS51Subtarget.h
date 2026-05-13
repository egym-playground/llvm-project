#ifndef LLVM_LIB_TARGET_MCS51_MCS51SUBTARGET_H
#define LLVM_LIB_TARGET_MCS51_MCS51SUBTARGET_H

#include "MCS51FrameLowering.h"
#include "MCS51ISelLowering.h"
#include "MCS51InstrInfo.h"
#include "llvm/ADT/StringRef.h"
#include "llvm/CodeGen/TargetSubtargetInfo.h"
#include <string>

#define GET_SUBTARGETINFO_HEADER
#include "MCS51GenSubtargetInfo.inc"

namespace llvm {
class Triple;
class MCS51TargetMachine;
class TargetRegisterInfo;

class MCS51Subtarget : public MCS51GenSubtargetInfo {
public:
  MCS51Subtarget(const Triple &TT, const std::string &CPU,
                 const std::string &FS, const MCS51TargetMachine &TM);

  const TargetInstrInfo *getInstrInfo() const override { return &InstrInfo; }
  const TargetRegisterInfo *getRegisterInfo() const override {
    return &InstrInfo.getRegisterInfo();
  }
  const TargetFrameLowering *getFrameLowering() const override {
    return &FrameLowering;
  }
  const TargetLowering *getTargetLowering() const override { return &TLInfo; }

  bool isC8051() const { return IsC8051; }

  void ParseSubtargetFeatures(StringRef CPU, StringRef TuneCPU, StringRef FS);

private:
  bool IsC8051 = false;
  MCS51FrameLowering FrameLowering;
  MCS51InstrInfo InstrInfo;
  MCS51TargetLowering TLInfo;
};
} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCS51SUBTARGET_H
