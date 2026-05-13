#ifndef LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51MCTARGETDESC_H
#define LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51MCTARGETDESC_H

#include "llvm/Support/DataTypes.h"
#include <memory>

namespace llvm {
class MCAsmBackend;
class MCCodeEmitter;
class MCContext;
class MCInstrInfo;
class MCObjectTargetWriter;
class MCRegisterInfo;
class MCSubtargetInfo;
class MCTargetOptions;
class Target;

MCCodeEmitter *createMCS51MCCodeEmitter(const MCInstrInfo &MCII,
                                        MCContext &Ctx);
MCAsmBackend *createMCS51AsmBackend(const Target &T, const MCSubtargetInfo &STI,
                                    const MCRegisterInfo &MRI,
                                    const MCTargetOptions &Options);
} // namespace llvm

#define GET_REGINFO_ENUM
#include "MCS51GenRegisterInfo.inc"

#define GET_INSTRINFO_ENUM
#define GET_INSTRINFO_MC_HELPER_DECLS
#include "MCS51GenInstrInfo.inc"

#define GET_SUBTARGETINFO_ENUM
#include "MCS51GenSubtargetInfo.inc"

#endif // LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51MCTARGETDESC_H
