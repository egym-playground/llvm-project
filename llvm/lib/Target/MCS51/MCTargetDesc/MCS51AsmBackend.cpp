#include "MCTargetDesc/MCS51FixupKinds.h"
#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/BinaryFormat/ELF.h"
#include "llvm/MC/MCAsmBackend.h"
#include "llvm/MC/MCAssembler.h"
#include "llvm/MC/MCContext.h"
#include "llvm/MC/MCELFObjectWriter.h"
#include "llvm/MC/MCFixup.h"
#include "llvm/MC/MCFixupKindInfo.h"
#include "llvm/MC/MCObjectWriter.h"
#include "llvm/MC/MCSubtargetInfo.h"
#include "llvm/MC/MCValue.h"
#include "llvm/Support/MathExtras.h"

using namespace llvm;

namespace {

static uint64_t adjustFixupValue(const MCFixup &Fixup, uint64_t Value,
                                 MCContext &Ctx) {
  switch (unsigned(Fixup.getKind())) {
  case FK_Data_1:
  case FK_Data_2:
  case FK_Data_4:
  case FK_Data_8:
    return Value;
  case MCS51::FK_MCS51_PCREL8: {
    int64_t Offset = static_cast<int64_t>(Value) - 1;
    if (!isInt<8>(Offset))
      Ctx.reportError(Fixup.getLoc(), "branch target out of range");
    return static_cast<uint8_t>(Offset & 0xff);
  }
  case MCS51::FK_MCS51_ADDR16:
    if (Value > 0xffff)
      Ctx.reportError(Fixup.getLoc(), "absolute jump target out of range");
    return Value & 0xffff;
  default:
    report_fatal_error(Twine("MCS51: unknown fixup kind: ") +
                       Twine(unsigned(Fixup.getKind())));
  }
}

class MCS51ELFObjectWriter : public MCELFObjectTargetWriter {
public:
  MCS51ELFObjectWriter()
      : MCELFObjectTargetWriter(false, ELF::ELFOSABI_STANDALONE,
                                ELF::EM_8051, /*HasRelocationAddend=*/true) {}

protected:
  unsigned getRelocType(MCContext &Ctx, const MCValue &Target,
                        const MCFixup &Fixup, bool IsPCRel) const override {
    (void)Ctx;
    (void)Target;
    (void)Fixup;
    (void)IsPCRel;
    return 0;
  }
};

class MCS51AsmBackend : public MCAsmBackend {
public:
  MCS51AsmBackend() : MCAsmBackend(llvm::endianness::big) {}

  void applyFixup(const MCAssembler &Asm, const MCFixup &Fixup,
                  const MCValue &Target, MutableArrayRef<char> Data,
                  uint64_t Value, bool IsResolved,
                  const MCSubtargetInfo *STI) const override {
    (void)Target;
    (void)IsResolved;
    (void)STI;

    Value = adjustFixupValue(Fixup, Value, Asm.getContext());

    const unsigned Offset = Fixup.getOffset();
    switch (unsigned(Fixup.getKind())) {
    case MCS51::FK_MCS51_PCREL8:
      // Object emission can preserve placeholder bytes when the current view is
      // smaller than the cumulative fixup offset recorded in the data fragment.
      if (Offset >= Data.size())
        return;
      Data[Offset] = static_cast<char>(Value & 0xff);
      return;
    case MCS51::FK_MCS51_ADDR16:
      if (Offset + 1 >= Data.size())
        return;
      Data[Offset] = static_cast<char>((Value >> 8) & 0xff);
      Data[Offset + 1] = static_cast<char>(Value & 0xff);
      return;
    default:
      report_fatal_error(Twine("MCS51: unsupported fixup kind in applyFixup: ") +
                         Twine(unsigned(Fixup.getKind())));
    }
  }

  std::unique_ptr<MCObjectTargetWriter> createObjectTargetWriter() const override {
    return std::make_unique<MCS51ELFObjectWriter>();
  }

  unsigned getNumFixupKinds() const override {
    return MCS51::NumTargetFixupKinds;
  }

  const MCFixupKindInfo &getFixupKindInfo(MCFixupKind Kind) const override {
    static const MCFixupKindInfo Infos[MCS51::NumTargetFixupKinds] = {
        {"FK_MCS51_PCREL8", 0, 8, MCFixupKindInfo::FKF_IsPCRel},
        {"FK_MCS51_ADDR16", 0, 16, 0},
    };

    if (Kind < FirstTargetFixupKind)
      return MCAsmBackend::getFixupKindInfo(Kind);

    assert(unsigned(Kind - FirstTargetFixupKind) < getNumFixupKinds() &&
           "Invalid kind");
    return Infos[Kind - FirstTargetFixupKind];
  }

  bool shouldForceRelocation(const MCAssembler &Asm, const MCFixup &Fixup,
                             const MCValue &Target,
                             const MCSubtargetInfo *STI) override {
    (void)Asm;
    (void)Fixup;
    (void)Target;
    (void)STI;
    return false;
  }

  bool writeNopData(raw_ostream &OS, uint64_t Count,
                    const MCSubtargetInfo *STI) const override {
    (void)STI;
    OS.write_zeros(Count);
    return true;
  }
};

} // namespace

MCAsmBackend *llvm::createMCS51AsmBackend(const Target &T,
                                          const MCSubtargetInfo &STI,
                                          const MCRegisterInfo &MRI,
                                          const MCTargetOptions &Options) {
  (void)T;
  (void)STI;
  (void)MRI;
  (void)Options;
  return new MCS51AsmBackend();
}
