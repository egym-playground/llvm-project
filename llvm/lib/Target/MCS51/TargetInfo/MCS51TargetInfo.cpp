#include "TargetInfo/MCS51TargetInfo.h"
#include "llvm/MC/TargetRegistry.h"

using namespace llvm;

Target &llvm::getTheMCS51Target() {
  static Target TheMCS51Target;
  return TheMCS51Target;
}

extern "C" LLVM_EXTERNAL_VISIBILITY void LLVMInitializeMCS51TargetInfo() {
  RegisterTarget<Triple::mcs51, /*HasJIT=*/false> X(
      getTheMCS51Target(), "mcs51", "MCS51 [experimental]", "MCS51");
}
