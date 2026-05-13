#include "MCS51MCAsmInfo.h"
#include "llvm/TargetParser/Triple.h"

using namespace llvm;

MCS51MCAsmInfo::MCS51MCAsmInfo(const Triple &TT,
                               const MCTargetOptions &Options) {
  CodePointerSize = 2;
  CalleeSaveStackSlotSize = 2;
  CommentString = ";";
  PrivateGlobalPrefix = ".L";
  PrivateLabelPrefix = ".L";
  UsesELFSectionDirectiveForBSS = true;
  SupportsDebugInformation = false;
}
