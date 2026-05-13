#include "MCS51InstPrinter.h"
#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/ADT/StringExtras.h"
#include "llvm/MC/MCExpr.h"
#include "llvm/MC/MCInst.h"
#include "llvm/MC/MCRegisterInfo.h"
#include "llvm/Support/ErrorHandling.h"
#include "llvm/Support/raw_ostream.h"

using namespace llvm;

namespace {

enum class RenderKind {
  AImm,
  AOperand,
  MovOp0A,
  FixedText,
  DirLoad,
  DirStore,
  DirReg,
  DirectOp0,
  DptrImm,
  Operand0,
  BitBranch,
  Cjne,
  Bare,
};

struct PrintInfo {
  unsigned Opcode;
  const char *Mnemonic;
  RenderKind Kind;
  const char *Text = nullptr;
  unsigned OperandIndex = 0;
};

static void printOperandWithPrinter(const MCS51InstPrinter &Printer,
                                    const MCOperand &MO, raw_ostream &O) {
  if (MO.isReg()) {
    Printer.printRegName(O, MO.getReg());
    return;
  }

  if (MO.isImm()) {
    O << MO.getImm();
    return;
  }

  if (MO.isExpr()) {
    MO.getExpr()->print(O, nullptr);
    return;
  }

  llvm_unreachable("Unsupported MCS51 MC operand");
}

static void printImm8(const MCOperand &MO, raw_ostream &O) {
  assert(MO.isImm() && "Expected immediate operand");
  O << static_cast<unsigned>(static_cast<uint8_t>(MO.getImm() & 0xff));
}

static void printDirectAddr(const MCOperand &MO, raw_ostream &O) {
  assert(MO.isImm() && "Expected direct-address operand");

  static constexpr std::pair<uint8_t, const char *> DirectNames[] = {
      {0x81, "sp"},  {0x82, "dpl"}, {0x83, "dph"},
      {0xD0, "psw"}, {0xE0, "acc"}, {0xF0, "b"},
  };

  const uint8_t DirectAddr = static_cast<uint8_t>(MO.getImm() & 0xff);
  for (const auto &[Addr, Name] : DirectNames) {
    if (Addr == DirectAddr) {
      O << Name;
      return;
    }
  }

  printImm8(MO, O);
}

static const PrintInfo &getPrintInfo(unsigned Opcode) {
  static constexpr PrintInfo Infos[] = {
      {MCS51::MOV_A_IMM8, "mov", RenderKind::AImm, nullptr, 1},
      {MCS51::MOV_A_REG, "mov", RenderKind::AOperand, nullptr, 1},
      {MCS51::MOV_REG_A, "mov", RenderKind::MovOp0A},
      {MCS51::MOV_A_IND_R0, "mov", RenderKind::FixedText, "a, @r0"},
      {MCS51::MOV_A_IND_R1, "mov", RenderKind::FixedText, "a, @r1"},
      {MCS51::MOV_IND_R0_A, "mov", RenderKind::FixedText, "@r0, a"},
      {MCS51::MOV_IND_R1_A, "mov", RenderKind::FixedText, "@r1, a"},
      {MCS51::MOV_A_DIR, "mov", RenderKind::DirLoad},
      {MCS51::MOV_DIR_A, "mov", RenderKind::DirStore},
      {MCS51::MOV_DIR_RN8, "mov", RenderKind::DirReg},
      {MCS51::MOV_DPTR_IMM16, "mov", RenderKind::DptrImm},
      {MCS51::PUSH_DIR, "push", RenderKind::DirectOp0},
      {MCS51::POP_DIR, "pop", RenderKind::DirectOp0},
      {MCS51::ADD_A_IMM8, "add", RenderKind::AImm, nullptr, 2},
      {MCS51::ADD_A_REG, "add", RenderKind::AOperand, nullptr, 2},
      {MCS51::ADDC_A_IMM8, "addc", RenderKind::AImm, nullptr, 2},
      {MCS51::ADDC_A_RN, "addc", RenderKind::AOperand, nullptr, 2},
      {MCS51::SUBB_A_IMM8, "subb", RenderKind::AImm, nullptr, 2},
      {MCS51::SUBB_A_REG, "subb", RenderKind::AOperand, nullptr, 2},
      {MCS51::ANL_A_IMM8, "anl", RenderKind::AImm, nullptr, 2},
      {MCS51::ANL_A_REG, "anl", RenderKind::AOperand, nullptr, 2},
      {MCS51::ORL_A_IMM8, "orl", RenderKind::AImm, nullptr, 2},
      {MCS51::ORL_A_REG, "orl", RenderKind::AOperand, nullptr, 2},
      {MCS51::XRL_A_IMM8, "xrl", RenderKind::AImm, nullptr, 2},
      {MCS51::XRL_A_REG, "xrl", RenderKind::AOperand, nullptr, 2},
      {MCS51::INC_A, "inc", RenderKind::FixedText, "a"},
      {MCS51::DEC_A, "dec", RenderKind::FixedText, "a"},
      {MCS51::MUL_AB, "mul", RenderKind::FixedText, "ab"},
      {MCS51::DIV_AB, "div", RenderKind::FixedText, "ab"},
      {MCS51::INC_DPTR, "inc", RenderKind::FixedText, "dptr"},
      {MCS51::MOVX_A_DPTR, "movx", RenderKind::FixedText, "a, @dptr"},
      {MCS51::MOVX_DPTR_A, "movx", RenderKind::FixedText, "@dptr, a"},
      {MCS51::LJMP, "ljmp", RenderKind::Operand0},
      {MCS51::LCALL, "lcall", RenderKind::Operand0},
      {MCS51::JMP_ADPTR, "jmp", RenderKind::FixedText, "@a+dptr"},
      {MCS51::JZ, "jz", RenderKind::Operand0},
      {MCS51::JNZ, "jnz", RenderKind::Operand0},
      {MCS51::JC, "jc", RenderKind::Operand0},
      {MCS51::JNC, "jnc", RenderKind::Operand0},
      {MCS51::JB_BIT, "jb", RenderKind::BitBranch},
      {MCS51::JNB_BIT, "jnb", RenderKind::BitBranch},
      {MCS51::CLR_C, "clr", RenderKind::FixedText, "c"},
      {MCS51::CJNE_A_IMM, "cjne", RenderKind::Cjne},
      {MCS51::RET, "ret", RenderKind::Bare},
      {MCS51::RETI, "reti", RenderKind::Bare},
  };

  for (const PrintInfo &Info : Infos)
    if (Info.Opcode == Opcode)
      return Info;

  llvm_unreachable("Unknown MCS51 opcode in InstPrinter");
}

} // namespace

void MCS51InstPrinter::printRegName(raw_ostream &O, MCRegister Reg) const {
  O << StringRef(MRI.getName(Reg)).lower();
}

std::pair<const char *, uint64_t>
MCS51InstPrinter::getMnemonic(const MCInst *MI) {
  return {getPrintInfo(MI->getOpcode()).Mnemonic, 0};
}

void MCS51InstPrinter::printInst(const MCInst *MI, uint64_t Address,
                                 StringRef Annot, const MCSubtargetInfo &STI,
                                 raw_ostream &O) {
  (void)Address;
  (void)STI;

  const PrintInfo &Info = getPrintInfo(MI->getOpcode());
  O << '\t' << Info.Mnemonic;

  switch (Info.Kind) {
  case RenderKind::AImm:
    O << "\ta, #";
    printImm8(MI->getOperand(Info.OperandIndex), O);
    break;
  case RenderKind::AOperand:
    O << "\ta, ";
    printOperandWithPrinter(*this, MI->getOperand(Info.OperandIndex), O);
    break;
  case RenderKind::MovOp0A:
    O << '\t';
    printOperandWithPrinter(*this, MI->getOperand(0), O);
    O << ", a";
    break;
  case RenderKind::FixedText:
    O << '\t' << Info.Text;
    break;
  case RenderKind::DirLoad:
    O << "\ta, ";
    printImm8(MI->getOperand(1), O);
    break;
  case RenderKind::DirStore:
    O << '\t';
    printImm8(MI->getOperand(0), O);
    O << ", a";
    break;
  case RenderKind::DirReg:
    O << '\t';
    printImm8(MI->getOperand(0), O);
    O << ", ";
    printOperandWithPrinter(*this, MI->getOperand(1), O);
    break;
  case RenderKind::DirectOp0:
    O << '\t';
    printDirectAddr(MI->getOperand(0), O);
    break;
  case RenderKind::DptrImm:
    O << "\tdptr, #";
    printOperandWithPrinter(*this, MI->getOperand(1), O);
    break;
  case RenderKind::Operand0:
    O << '\t';
    printOperandWithPrinter(*this, MI->getOperand(0), O);
    break;
  case RenderKind::BitBranch:
    O << '\t';
    printImm8(MI->getOperand(0), O);
    O << ", ";
    printOperandWithPrinter(*this, MI->getOperand(1), O);
    break;
  case RenderKind::Cjne:
    O << "\ta, #";
    printImm8(MI->getOperand(1), O);
    O << ", ";
    printOperandWithPrinter(*this, MI->getOperand(2), O);
    break;
  case RenderKind::Bare:
    break;
  }

  printAnnotation(O, Annot);
}
