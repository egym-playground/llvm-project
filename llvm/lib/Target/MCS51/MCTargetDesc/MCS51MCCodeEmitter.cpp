#include "MCTargetDesc/MCS51FixupKinds.h"
#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/MC/MCCodeEmitter.h"
#include "llvm/MC/MCContext.h"
#include "llvm/MC/MCFixup.h"
#include "llvm/MC/MCInst.h"
#include "llvm/MC/MCInstrInfo.h"
#include "llvm/MC/MCSubtargetInfo.h"
#include "llvm/Support/ErrorHandling.h"

#include <cassert>

using namespace llvm;

namespace {

static uint8_t getImm8(const MCOperand &Operand) {
  assert(Operand.isImm() && "Expected immediate operand");
  return static_cast<uint8_t>(Operand.getImm() & 0xff);
}

static uint8_t getRegNum(const MCOperand &Operand) {
  assert(Operand.isReg() && "Expected register operand");

  switch (Operand.getReg()) {
  case MCS51::R0:
    return 0;
  case MCS51::R1:
    return 1;
  case MCS51::R2:
    return 2;
  case MCS51::R3:
    return 3;
  case MCS51::R4:
    return 4;
  case MCS51::R5:
    return 5;
  case MCS51::R6:
    return 6;
  case MCS51::R7:
    return 7;
  default:
    report_fatal_error(
        "MCS51: unexpected register in getRegNum — expected R0-R7");
  }
}

static void encodePCRel8(const MCOperand &Operand, SmallVectorImpl<char> &CB,
                         SmallVectorImpl<MCFixup> &Fixups) {
  if (Operand.isImm()) {
    CB.push_back(static_cast<char>(Operand.getImm() & 0xff));
    return;
  }

  assert(Operand.isExpr() && "Expected branch target operand");
  Fixups.push_back(MCFixup::create(CB.size(), Operand.getExpr(),
                                   (MCFixupKind)MCS51::FK_MCS51_PCREL8));
  CB.push_back(0);
}

static void encodeAddr16(const MCOperand &Operand, SmallVectorImpl<char> &CB,
                         SmallVectorImpl<MCFixup> &Fixups) {
  if (Operand.isImm()) {
    const uint16_t Imm = static_cast<uint16_t>(Operand.getImm() & 0xffff);
    CB.push_back(static_cast<char>((Imm >> 8) & 0xff));
    CB.push_back(static_cast<char>(Imm & 0xff));
    return;
  }

  assert(Operand.isExpr() && "Expected absolute branch target operand");
  Fixups.push_back(MCFixup::create(CB.size(), Operand.getExpr(),
                                   (MCFixupKind)MCS51::FK_MCS51_ADDR16));
  CB.push_back(0);
  CB.push_back(0);
}

class MCS51MCCodeEmitter : public MCCodeEmitter {
public:
  MCS51MCCodeEmitter(MCContext &Ctx, const MCInstrInfo &MCII) {
    (void)Ctx;
    (void)MCII;
  }

  void encodeInstruction(const MCInst &MI, SmallVectorImpl<char> &CB,
                         SmallVectorImpl<MCFixup> &Fixups,
                         const MCSubtargetInfo &STI) const override {
    (void)STI;

    switch (MI.getOpcode()) {
    case MCS51::MOV_A_IMM8:
      assert(MI.getOperand(0).getReg() == MCS51::A &&
             "MOV_A_IMM8 destination must be register A");
      CB.push_back(static_cast<char>(0x74));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(1))));
      return;
    case MCS51::ADD_A_IMM8:
      CB.push_back(static_cast<char>(0x24));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(2))));
      return;
    case MCS51::ADD_A_REG:
      CB.push_back(static_cast<char>(0x28 | getRegNum(MI.getOperand(2))));
      return;
    case MCS51::ADDC_A_IMM8:
      CB.push_back(static_cast<char>(0x34));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(2))));
      return;
    case MCS51::ADDC_A_RN:
      CB.push_back(static_cast<char>(0x38 | getRegNum(MI.getOperand(2))));
      return;
    case MCS51::SUBB_CMP_IMM8:
      CB.push_back(static_cast<char>(0x94));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(0))));
      return;
    case MCS51::SUBB_CMP_REG:
      CB.push_back(static_cast<char>(0x98 | getRegNum(MI.getOperand(0))));
      return;
    case MCS51::SUBB_A_IMM8:
      CB.push_back(static_cast<char>(0x94));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(2))));
      return;
    case MCS51::SUBB_A_REG:
      CB.push_back(static_cast<char>(0x98 | getRegNum(MI.getOperand(2))));
      return;
    case MCS51::ANL_A_IMM8:
      CB.push_back(static_cast<char>(0x54));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(2))));
      return;
    case MCS51::ANL_A_REG:
      CB.push_back(static_cast<char>(0x58 | getRegNum(MI.getOperand(2))));
      return;
    case MCS51::ORL_A_IMM8:
      CB.push_back(static_cast<char>(0x44));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(2))));
      return;
    case MCS51::ORL_A_REG:
      CB.push_back(static_cast<char>(0x48 | getRegNum(MI.getOperand(2))));
      return;
    case MCS51::XRL_A_IMM8:
      CB.push_back(static_cast<char>(0x64));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(2))));
      return;
    case MCS51::XRL_A_REG:
      CB.push_back(static_cast<char>(0x68 | getRegNum(MI.getOperand(2))));
      return;
    case MCS51::INC_A:
      CB.push_back(static_cast<char>(0x04));
      return;
    case MCS51::DEC_A:
      CB.push_back(static_cast<char>(0x14));
      return;
    case MCS51::MUL_AB:
      CB.push_back(static_cast<char>(0xA4));
      return;
    case MCS51::DIV_AB:
      CB.push_back(static_cast<char>(0x84));
      return;
    case MCS51::MOV_A_REG:
      CB.push_back(static_cast<char>(0xE8 | getRegNum(MI.getOperand(1))));
      return;
    case MCS51::MOV_REG_A:
      CB.push_back(static_cast<char>(0xF8 | getRegNum(MI.getOperand(0))));
      return;
    case MCS51::MOV_A_IND_R0:
      assert(MI.getOperand(0).getReg() == MCS51::A &&
             "MOV_A_IND_R0 destination must be A");
      CB.push_back(static_cast<char>(0xE6));
      return;
    case MCS51::MOV_A_IND_R1:
      assert(MI.getOperand(0).getReg() == MCS51::A &&
             "MOV_A_IND_R1 destination must be A");
      CB.push_back(static_cast<char>(0xE7));
      return;
    case MCS51::MOV_IND_R0_A:
      assert(MI.getOperand(0).getReg() == MCS51::A &&
             "MOV_IND_R0_A source must be A");
      CB.push_back(static_cast<char>(0xF6));
      return;
    case MCS51::MOV_IND_R1_A:
      assert(MI.getOperand(0).getReg() == MCS51::A &&
             "MOV_IND_R1_A source must be A");
      CB.push_back(static_cast<char>(0xF7));
      return;
    case MCS51::MOV_A_DIR:
      assert(MI.getOperand(0).getReg() == MCS51::A &&
             "MOV_A_DIR destination must be A");
      CB.push_back(static_cast<char>(0xE5));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(1))));
      return;
    case MCS51::MOV_DIR_A:
      assert(MI.getOperand(1).getReg() == MCS51::A &&
             "MOV_DIR_A source must be A");
      CB.push_back(static_cast<char>(0xF5));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(0))));
      return;
    case MCS51::MOV_DIR_RN8:
      CB.push_back(static_cast<char>(0x88 | getRegNum(MI.getOperand(1))));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(0))));
      return;
    case MCS51::PUSH_DIR:
      CB.push_back(static_cast<char>(0xC0));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(0))));
      return;
    case MCS51::POP_DIR:
      CB.push_back(static_cast<char>(0xD0));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(0))));
      return;
    case MCS51::MOV_DPTR_IMM16:
      assert(MI.getOperand(0).getReg() == MCS51::DPTR &&
             "MOV_DPTR_IMM16 destination must be DPTR");
      CB.push_back(static_cast<char>(0x90));
      encodeAddr16(MI.getOperand(1), CB, Fixups);
      return;
    case MCS51::INC_DPTR:
      assert(MI.getOperand(0).getReg() == MCS51::DPTR &&
             "INC_DPTR destination must be DPTR");
      assert(MI.getOperand(1).getReg() == MCS51::DPTR &&
             "INC_DPTR source must be DPTR");
      CB.push_back(static_cast<char>(0xA3));
      return;
    case MCS51::MOVX_A_DPTR:
      assert(MI.getOperand(0).getReg() == MCS51::A &&
             "MOVX_A_DPTR destination must be A");
      assert(MI.getOperand(1).getReg() == MCS51::DPTR &&
             "MOVX_A_DPTR pointer must be DPTR");
      CB.push_back(static_cast<char>(0xE0));
      return;
    case MCS51::MOVX_DPTR_A:
      assert(MI.getOperand(0).getReg() == MCS51::DPTR &&
             "MOVX_DPTR_A pointer must be DPTR");
      assert(MI.getOperand(1).getReg() == MCS51::A &&
             "MOVX_DPTR_A source must be A");
      CB.push_back(static_cast<char>(0xF0));
      return;
    case MCS51::LJMP:
      CB.push_back(static_cast<char>(0x02));
      encodeAddr16(MI.getOperand(0), CB, Fixups);
      return;
    case MCS51::LCALL:
      CB.push_back(static_cast<char>(0x12));
      encodeAddr16(MI.getOperand(0), CB, Fixups);
      return;
    case MCS51::JMP_ADPTR:
      CB.push_back(static_cast<char>(0x73));
      return;
    case MCS51::JZ:
      CB.push_back(static_cast<char>(0x60));
      encodePCRel8(MI.getOperand(0), CB, Fixups);
      return;
    case MCS51::JNZ:
      CB.push_back(static_cast<char>(0x70));
      encodePCRel8(MI.getOperand(0), CB, Fixups);
      return;
    case MCS51::JC:
      CB.push_back(static_cast<char>(0x40));
      encodePCRel8(MI.getOperand(0), CB, Fixups);
      return;
    case MCS51::JNC:
      CB.push_back(static_cast<char>(0x50));
      encodePCRel8(MI.getOperand(0), CB, Fixups);
      return;
    case MCS51::JB_BIT:
      CB.push_back(static_cast<char>(0x20));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(0))));
      encodePCRel8(MI.getOperand(1), CB, Fixups);
      return;
    case MCS51::JNB_BIT:
      CB.push_back(static_cast<char>(0x30));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(0))));
      encodePCRel8(MI.getOperand(1), CB, Fixups);
      return;
    case MCS51::CLR_C:
      CB.push_back(static_cast<char>(0xC3));
      return;
    case MCS51::CJNE_A_IMM:
      CB.push_back(static_cast<char>(0xB4));
      CB.push_back(static_cast<char>(getImm8(MI.getOperand(1))));
      encodePCRel8(MI.getOperand(2), CB, Fixups);
      return;
    case MCS51::RET:
      CB.push_back(static_cast<char>(0x22));
      return;
    case MCS51::RETI:
      CB.push_back(static_cast<char>(0x32));
      return;
    default:
      report_fatal_error(Twine("MCS51: unhandled opcode in MCCodeEmitter: ") +
                         Twine(MI.getOpcode()));
    }
  }
};

} // namespace

MCCodeEmitter *llvm::createMCS51MCCodeEmitter(const MCInstrInfo &MCII,
                                              MCContext &Ctx) {
  return new MCS51MCCodeEmitter(Ctx, MCII);
}
