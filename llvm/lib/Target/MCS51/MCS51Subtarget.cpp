#include "MCS51Subtarget.h"
#include "MCS51TargetMachine.h"

#define DEBUG_TYPE "mcs51-subtarget"

#define GET_SUBTARGETINFO_ENUM
#define GET_SUBTARGETINFO_TARGET_DESC
#define GET_SUBTARGETINFO_CTOR
#include "MCS51GenSubtargetInfo.inc"

using namespace llvm;

MCS51Subtarget::MCS51Subtarget(const Triple &TT, const std::string &CPU,
                               const std::string &FS,
                               const MCS51TargetMachine &TM)
    : MCS51GenSubtargetInfo(TT, CPU, /*TuneCPU=*/CPU, FS), InstrInfo(),
      TLInfo(TM) {
  ParseSubtargetFeatures(CPU, /*TuneCPU=*/CPU, FS);
}
