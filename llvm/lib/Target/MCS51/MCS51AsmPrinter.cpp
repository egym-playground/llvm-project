#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "TargetInfo/MCS51TargetInfo.h"
#include "llvm/ADT/StringRef.h"
#include "llvm/CodeGen/AsmPrinter.h"
#include "llvm/CodeGen/MachineBasicBlock.h"
#include "llvm/CodeGen/MachineInstr.h"
#include "llvm/MC/MCExpr.h"
#include "llvm/MC/MCInst.h"
#include "llvm/MC/MCRegisterInfo.h"
#include "llvm/MC/MCStreamer.h"
#include "llvm/MC/TargetRegistry.h"
#include "llvm/Support/ErrorHandling.h"
#include "llvm/Target/TargetMachine.h"

using namespace llvm;

namespace {

static bool lowerCompareSubbAlias(const MachineInstr *MI, MCInst &OutMI) {
  if (MI->getOpcode() == MCS51::SUBB_CMP_IMM8) {
    OutMI.setOpcode(MCS51::SUBB_A_IMM8);
    OutMI.addOperand(MCOperand::createReg(MCS51::A));
    OutMI.addOperand(MCOperand::createReg(MCS51::A));
    OutMI.addOperand(MCOperand::createImm(MI->getOperand(0).getImm()));
    return true;
  }

  if (MI->getOpcode() == MCS51::SUBB_CMP_REG) {
    OutMI.setOpcode(MCS51::SUBB_A_REG);
    OutMI.addOperand(MCOperand::createReg(MCS51::A));
    OutMI.addOperand(MCOperand::createReg(MCS51::A));
    OutMI.addOperand(MCOperand::createReg(MI->getOperand(0).getReg()));
    return true;
  }

  return false;
}

class MCS51AsmPrinter : public AsmPrinter {
public:
  MCS51AsmPrinter(TargetMachine &TM, std::unique_ptr<MCStreamer> Streamer)
      : AsmPrinter(TM, std::move(Streamer)), MRI(*TM.getMCRegisterInfo()) {}

  StringRef getPassName() const override { return "MCS51 Assembly Printer"; }

  void printOperand(const MachineInstr *MI, unsigned OpNo, raw_ostream &O);
  void emitInstruction(const MachineInstr *MI) override;

private:
  MCOperand lowerOperand(const MachineOperand &MO) const;
  void appendExplicitOperands(const MachineInstr *MI, MCInst &OutMI);

  const MCRegisterInfo &MRI;
};

} // namespace

void MCS51AsmPrinter::printOperand(const MachineInstr *MI, unsigned OpNo,
                                   raw_ostream &O) {
  const MachineOperand &MO = MI->getOperand(OpNo);

  switch (MO.getType()) {
  case MachineOperand::MO_Register:
    O << StringRef(MRI.getName(MO.getReg())).lower();
    return;
  case MachineOperand::MO_Immediate:
    O << MO.getImm();
    return;
  case MachineOperand::MO_MachineBasicBlock:
    O << *MO.getMBB()->getSymbol();
    return;
  default:
    llvm_unreachable("Unsupported MCS51 operand type");
  }
}

MCOperand MCS51AsmPrinter::lowerOperand(const MachineOperand &MO) const {
  switch (MO.getType()) {
  case MachineOperand::MO_Immediate:
    return MCOperand::createImm(MO.getImm());
  case MachineOperand::MO_MachineBasicBlock:
    return MCOperand::createExpr(
        MCSymbolRefExpr::create(MO.getMBB()->getSymbol(), OutContext));
  case MachineOperand::MO_GlobalAddress:
    return MCOperand::createExpr(
        MCSymbolRefExpr::create(getSymbol(MO.getGlobal()), OutContext));
  case MachineOperand::MO_ExternalSymbol:
    return MCOperand::createExpr(MCSymbolRefExpr::create(
        GetExternalSymbolSymbol(MO.getSymbolName()), OutContext));
  default:
    llvm_unreachable("Unsupported MCS51 machine operand");
  }
}

void MCS51AsmPrinter::appendExplicitOperands(const MachineInstr *MI,
                                             MCInst &OutMI) {
  for (const MachineOperand &MO : MI->operands()) {
    if (MO.isReg()) {
      if (!MO.isImplicit() && MO.getReg())
        OutMI.addOperand(MCOperand::createReg(MO.getReg()));
      continue;
    }

    OutMI.addOperand(lowerOperand(MO));
  }
}

void MCS51AsmPrinter::emitInstruction(const MachineInstr *MI) {
  if (MI->getOpcode() == MCS51::ADJCALLSTACKDOWN ||
      MI->getOpcode() == MCS51::ADJCALLSTACKUP)
    return;

  MCInst OutMI;
  if (!(OutStreamer->hasRawTextSupport() && lowerCompareSubbAlias(MI, OutMI))) {
    OutMI.setOpcode(MI->getOpcode());
    appendExplicitOperands(MI, OutMI);
  }

  EmitToStreamer(*OutStreamer, OutMI);
}

extern "C" LLVM_EXTERNAL_VISIBILITY void LLVMInitializeMCS51AsmPrinter() {
  RegisterAsmPrinter<MCS51AsmPrinter> X(getTheMCS51Target());
}
