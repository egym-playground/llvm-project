#ifndef LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51FIXUPKINDS_H
#define LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51FIXUPKINDS_H

#include "llvm/MC/MCFixup.h"

namespace llvm {
namespace MCS51 {

enum Fixups {
  FK_MCS51_PCREL8 = FirstTargetFixupKind,
  FK_MCS51_ADDR16,

  LastTargetFixupKind,
  NumTargetFixupKinds = LastTargetFixupKind - FirstTargetFixupKind
};

} // namespace MCS51
} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51FIXUPKINDS_H
