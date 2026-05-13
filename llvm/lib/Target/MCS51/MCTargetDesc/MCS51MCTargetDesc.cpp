#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "MCS51InstPrinter.h"
#include "MCS51MCAsmInfo.h"
#include "TargetInfo/MCS51TargetInfo.h"
#include "llvm/MC/MCContext.h"
#include "llvm/MC/MCInstrInfo.h"
#include "llvm/MC/MCRegisterInfo.h"
#include "llvm/MC/MCSubtargetInfo.h"
#include "llvm/MC/TargetRegistry.h"
#include "llvm/TargetParser/Triple.h"

#define GET_INSTRINFO_MC_DESC
#define ENABLE_INSTR_PREDICATE_VERIFIER
#include "MCS51GenInstrInfo.inc"

#define GET_REGINFO_MC_DESC
#include "MCS51GenRegisterInfo.inc"

#define GET_SUBTARGETINFO_MC_DESC
#include "MCS51GenSubtargetInfo.inc"

using namespace llvm;

static MCInstrInfo *createMCS51MCInstrInfo() {
  auto *X = new MCInstrInfo();
  InitMCS51MCInstrInfo(X);
  return X;
}

static MCRegisterInfo *createMCS51MCRegisterInfo(const Triple &TT) {
  auto *X = new MCRegisterInfo();
  InitMCS51MCRegisterInfo(X, 0);
  return X;
}

static MCSubtargetInfo *createMCS51MCSubtargetInfo(const Triple &TT,
                                                   StringRef CPU,
                                                   StringRef FS) {
  StringRef NormalizedCPU = CPU.empty() ? "generic" : CPU;
  return createMCS51MCSubtargetInfoImpl(TT, NormalizedCPU, NormalizedCPU, FS);
}

static MCAsmInfo *createMCS51MCAsmInfo(const MCRegisterInfo &MRI,
                                       const Triple &TT,
                                       const MCTargetOptions &Options) {
  return new MCS51MCAsmInfo(TT, Options);
}

static MCInstPrinter *createMCS51MCInstPrinter(const Triple &T,
                                                unsigned SyntaxVariant,
                                                const MCAsmInfo &MAI,
                                                const MCInstrInfo &MII,
                                                const MCRegisterInfo &MRI) {
  if (SyntaxVariant == 0)
    return new MCS51InstPrinter(MAI, MII, MRI);
  return nullptr;
}

extern "C" LLVM_EXTERNAL_VISIBILITY void LLVMInitializeMCS51TargetMC() {
  Target &T = getTheMCS51Target();
  RegisterMCAsmInfoFn X(T, createMCS51MCAsmInfo);
  TargetRegistry::RegisterMCInstrInfo(T, createMCS51MCInstrInfo);
  TargetRegistry::RegisterMCRegInfo(T, createMCS51MCRegisterInfo);
  TargetRegistry::RegisterMCSubtargetInfo(T, createMCS51MCSubtargetInfo);
  TargetRegistry::RegisterMCInstPrinter(T, createMCS51MCInstPrinter);
  TargetRegistry::RegisterMCCodeEmitter(T, createMCS51MCCodeEmitter);
  TargetRegistry::RegisterMCAsmBackend(T, createMCS51AsmBackend);
}
