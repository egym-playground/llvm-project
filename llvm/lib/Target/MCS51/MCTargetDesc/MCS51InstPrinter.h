#ifndef LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51INSTPRINTER_H
#define LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51INSTPRINTER_H

#include "llvm/MC/MCInstPrinter.h"

namespace llvm {

class MCS51InstPrinter : public MCInstPrinter {
public:
  MCS51InstPrinter(const MCAsmInfo &MAI, const MCInstrInfo &MII,
                   const MCRegisterInfo &MRI)
      : MCInstPrinter(MAI, MII, MRI) {}

  void printRegName(raw_ostream &O, MCRegister Reg) const override;
  void printInst(const MCInst *MI, uint64_t Address, StringRef Annot,
                 const MCSubtargetInfo &STI, raw_ostream &O) override;
  std::pair<const char *, uint64_t> getMnemonic(const MCInst *MI) override;

private:
  void printOperand(const MCOperand &MO, raw_ostream &O) const;
};

} // namespace llvm

#endif // LLVM_LIB_TARGET_MCS51_MCTARGETDESC_MCS51INSTPRINTER_H
