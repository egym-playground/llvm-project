#include "MCS51InstrInfo.h"

#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/ADT/ArrayRef.h"
#include "llvm/CodeGen/MachineFrameInfo.h"
#include "llvm/CodeGen/MachineFunction.h"
#include "llvm/CodeGen/MachineInstrBuilder.h"
#include "llvm/CodeGen/MachineMemOperand.h"
#include "llvm/Support/ErrorHandling.h"

#include <optional>

#define GET_INSTRINFO_CTOR_DTOR
#include "MCS51GenInstrInfo.inc"

using namespace llvm;

static std::optional<uint8_t> getDirectByteAddr(MCRegister Reg);

static bool expandSubPseudo(const MCS51InstrInfo &TII, MachineInstr &MI,
                            MachineBasicBlock &MBB, const DebugLoc &DL) {
  const unsigned RealOpcode = MI.getOpcode() == MCS51::SUB_A_IMM8
                                  ? MCS51::SUBB_A_IMM8
                                  : MCS51::SUBB_A_REG;
  BuildMI(MBB, MI, DL, TII.get(MCS51::CLR_C));
  BuildMI(MBB, MI, DL, TII.get(RealOpcode))
      .add(MI.getOperand(0))
      .add(MI.getOperand(1))
      .add(MI.getOperand(2));
  MI.eraseFromParent();
  return true;
}

static bool expandABOpPseudo(const MCS51InstrInfo &TII, MachineInstr &MI,
                             MachineBasicBlock &MBB, const DebugLoc &DL) {
  const MCRegister DestReg = MI.getOperand(0).getReg();
  const MCRegister LHSReg = MI.getOperand(1).getReg();
  const MCRegister RHSReg = MI.getOperand(2).getReg();
  TII.copyPhysReg(MBB, MI, DL, MCS51::A, LHSReg, MI.getOperand(1).isKill());
  TII.copyPhysReg(MBB, MI, DL, MCS51::B, RHSReg, MI.getOperand(2).isKill());
  BuildMI(MBB, MI, DL,
          TII.get(MI.getOpcode() == MCS51::MUL8_GR8 ? MCS51::MUL_AB
                                                    : MCS51::DIV_AB));
  const MCRegister ResultReg =
      MI.getOpcode() == MCS51::UREM8_GR8 ? MCS51::B : MCS51::A;
  TII.copyPhysReg(MBB, MI, DL, DestReg, ResultReg, false);
  MI.eraseFromParent();
  return true;
}

static bool expandPushPseudo(const MCS51InstrInfo &TII, MachineInstr &MI,
                             MachineBasicBlock &MBB, const DebugLoc &DL) {
  MCRegister SrcReg = MI.getOperand(0).getReg();
  std::optional<uint8_t> DirectAddr = getDirectByteAddr(SrcReg);
  if (!DirectAddr)
    report_fatal_error(
        "MCS51: PUSH_GR8 requires a direct-addressable byte register");
  BuildMI(MBB, MI, DL, TII.get(MCS51::PUSH_DIR)).addImm(*DirectAddr);
  MI.eraseFromParent();
  return true;
}

static bool expandAdjustStackPseudo(const MCS51InstrInfo &TII, MachineInstr &MI,
                                    MachineBasicBlock &MBB,
                                    const DebugLoc &DL) {
  const int Amount = MI.getOperand(0).getImm();
  if (Amount != 0) {
    BuildMI(MBB, MI, DL, TII.get(MCS51::MOV_DIR_A))
        .addImm(0xF0)
        .addReg(MCS51::A);
    BuildMI(MBB, MI, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A).addImm(0x81);
    BuildMI(MBB, MI, DL, TII.get(MCS51::ADD_A_IMM8), MCS51::A)
        .addReg(MCS51::A)
        .addImm(Amount);
    BuildMI(MBB, MI, DL, TII.get(MCS51::MOV_DIR_A))
        .addImm(0x81)
        .addReg(MCS51::A);
    BuildMI(MBB, MI, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A).addImm(0xF0);
  }
  MI.eraseFromParent();
  return true;
}

static bool expandIndirectTransferPseudo(const MCS51InstrInfo &TII,
                                         MachineInstr &MI,
                                         MachineBasicBlock &MBB,
                                         const DebugLoc &DL) {
  BuildMI(MBB, MI, DL, TII.get(MCS51::MOV_DIR_RN8))
      .addImm(0x83)
      .addReg(MCS51::R6);
  BuildMI(MBB, MI, DL, TII.get(MCS51::MOV_DIR_RN8))
      .addImm(0x82)
      .addReg(MCS51::R7)
      .addReg(MCS51::DPTR, RegState::Define | RegState::Implicit);
  BuildMI(MBB, MI, DL, TII.get(MCS51::MOV_A_IMM8), MCS51::A).addImm(0);
  BuildMI(MBB, MI, DL, TII.get(MCS51::JMP_ADPTR));
  MI.eraseFromParent();
  return true;
}

static std::optional<uint8_t> getDirectByteAddr(MCRegister Reg) {
  switch (Reg) {
  case MCS51::A:
    return 0xE0;
  case MCS51::B:
    return 0xF0;
  case MCS51::R0:
    return 0x00;
  case MCS51::R1:
    return 0x01;
  case MCS51::R2:
    return 0x02;
  case MCS51::R3:
    return 0x03;
  case MCS51::R4:
    return 0x04;
  case MCS51::R5:
    return 0x05;
  case MCS51::R6:
    return 0x06;
  case MCS51::R7:
    return 0x07;
  case MCS51::SP:
    return 0x81;
  case MCS51::DPL:
    return 0x82;
  case MCS51::DPH:
    return 0x83;
  case MCS51::PSW:
    return 0xD0;
  default:
    return std::nullopt;
  }
}

MCS51InstrInfo::MCS51InstrInfo() : MCS51GenInstrInfo(), RI() {}

bool MCS51InstrInfo::expandPostRAPseudo(MachineInstr &MI) const {
  MachineBasicBlock &MBB = *MI.getParent();
  const DebugLoc DL = MI.getDebugLoc();

  switch (MI.getOpcode()) {
  case MCS51::SUB_A_IMM8:
  case MCS51::SUB_A_REG:
    return expandSubPseudo(*this, MI, MBB, DL);
  case MCS51::PUSH_GR8:
    return expandPushPseudo(*this, MI, MBB, DL);
  case MCS51::MUL8_GR8:
  case MCS51::UDIV8_GR8:
  case MCS51::UREM8_GR8:
    return expandABOpPseudo(*this, MI, MBB, DL);
  case MCS51::ADJSP_IMM8:
    return expandAdjustStackPseudo(*this, MI, MBB, DL);
  case MCS51::BRIND_R67:
  case MCS51::CALL_IND_R67:
    return expandIndirectTransferPseudo(*this, MI, MBB, DL);
  default:
    return false;
  }
}

void MCS51InstrInfo::copyPhysReg(MachineBasicBlock &MBB,
                                 MachineBasicBlock::iterator MI,
                                 const DebugLoc &DL, MCRegister DestReg,
                                 MCRegister SrcReg, bool KillSrc) const {
  if (DestReg == SrcReg)
    return;

  if (DestReg == MCS51::A && MCS51::RN8RegClass.contains(SrcReg)) {
    BuildMI(MBB, MI, DL, get(MCS51::MOV_A_REG), DestReg)
        .addReg(SrcReg, getKillRegState(KillSrc));
    return;
  }

  if (MCS51::RN8RegClass.contains(DestReg) &&
      MCS51::RN8RegClass.contains(SrcReg)) {
    BuildMI(MBB, MI, DL, get(MCS51::MOV_A_REG), MCS51::A)
        .addReg(SrcReg, getKillRegState(KillSrc));
    BuildMI(MBB, MI, DL, get(MCS51::MOV_REG_A), DestReg).addReg(MCS51::A);
    return;
  }

  if (SrcReg != MCS51::A)
    if (std::optional<uint8_t> SrcAddr = getDirectByteAddr(SrcReg)) {
      if (DestReg == MCS51::A) {
        BuildMI(MBB, MI, DL, get(MCS51::MOV_A_DIR), DestReg).addImm(*SrcAddr);
        return;
      }

      if (std::optional<uint8_t> DestAddr = getDirectByteAddr(DestReg)) {
        BuildMI(MBB, MI, DL, get(MCS51::MOV_A_DIR), MCS51::A).addImm(*SrcAddr);
        BuildMI(MBB, MI, DL, get(MCS51::MOV_DIR_A))
            .addImm(*DestAddr)
            .addReg(MCS51::A);
        return;
      }
    }

  if (SrcReg == MCS51::A && MCS51::RN8RegClass.contains(DestReg)) {
    BuildMI(MBB, MI, DL, get(MCS51::MOV_REG_A), DestReg)
        .addReg(SrcReg, getKillRegState(KillSrc));
    return;
  }

  if (SrcReg == MCS51::A) {
    if (std::optional<uint8_t> DestAddr = getDirectByteAddr(DestReg)) {
      BuildMI(MBB, MI, DL, get(MCS51::MOV_DIR_A))
          .addImm(*DestAddr)
          .addReg(SrcReg, getKillRegState(KillSrc));
      return;
    }
  }

  if (MCS51::RN8RegClass.contains(SrcReg)) {
    if (std::optional<uint8_t> DestAddr = getDirectByteAddr(DestReg)) {
      BuildMI(MBB, MI, DL, get(MCS51::MOV_DIR_RN8))
          .addImm(*DestAddr)
          .addReg(SrcReg, getKillRegState(KillSrc));
      return;
    }
  }

  report_fatal_error(Twine("MCS51: unsupported reg-to-reg copy (DestReg=") +
                     Twine(DestReg) + ", SrcReg=" + Twine(SrcReg) + ")");
}

/// Insert an unconditional branch (\c LJMP) at the end of \p MBB.
///
/// Conditional and two-way branches are not yet supported because
/// \c analyzeBranch and \c removeBranch are not implemented; requesting either
/// invokes \c report_fatal_error.
///
/// LJMP encoding: 1-byte opcode (0x02) + 2-byte absolute address = 3 bytes.
/// \p BytesAdded is incremented by 3 when non-null.
unsigned MCS51InstrInfo::insertBranch(
    MachineBasicBlock &MBB, MachineBasicBlock *TBB, MachineBasicBlock *FBB,
    ArrayRef<MachineOperand> Cond, const DebugLoc &DL, int *BytesAdded) const {
  if (!TBB)
    report_fatal_error("MCS51: insertBranch requires a non-null TBB");
  // Only unconditional branches are supported for now; conditional
  // insertBranch requires analyzeBranch / removeBranch to be consistent.
  if (!Cond.empty() || FBB)
    report_fatal_error("MCS51: conditional insertBranch not yet implemented");
  BuildMI(&MBB, DL, get(MCS51::LJMP)).addMBB(TBB);
  if (BytesAdded)
    *BytesAdded += 3; // LJMP: opcode(1) + addr_hi(1) + addr_lo(1)
  return 1;
}

void MCS51InstrInfo::storeRegToStackSlot(
    MachineBasicBlock &MBB, MachineBasicBlock::iterator MI, Register SrcReg,
    bool isKill, int FrameIdx, const TargetRegisterClass *RC,
    const TargetRegisterInfo *TRI, Register VReg) const {
  (void)TRI;
  (void)VReg;

  const DebugLoc DL = MI != MBB.end() ? MI->getDebugLoc() : DebugLoc();
  MachineFunction &MF = *MBB.getParent();
  const MachineFrameInfo &MFI = MF.getFrameInfo();
  auto *MMO = MF.getMachineMemOperand(
      MachinePointerInfo::getFixedStack(MF, FrameIdx),
      MachineMemOperand::MOStore, MFI.getObjectSize(FrameIdx),
      MFI.getObjectAlign(FrameIdx));

  if (RC == &MCS51::ACCRegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::ST_FI_A))
        .addFrameIndex(FrameIdx)
        .addReg(SrcReg, getKillRegState(isKill))
        .addMemOperand(MMO);
    return;
  }

  if (RC == &MCS51::RN8RegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::ST_FI_RN8))
        .addFrameIndex(FrameIdx)
        .addReg(SrcReg, getKillRegState(isKill))
        .addMemOperand(MMO);
    return;
  }

  if (RC == &MCS51::GR8RegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::ST_FI_GR8))
        .addFrameIndex(FrameIdx)
        .addReg(SrcReg, getKillRegState(isKill))
        .addMemOperand(MMO);
    return;
  }

  if (RC == &MCS51::GR16RegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::ST_FI_GR16))
        .addFrameIndex(FrameIdx)
        .addReg(SrcReg, getKillRegState(isKill))
        .addMemOperand(MMO);
    return;
  }

  report_fatal_error(
      Twine("MCS51: storeRegToStackSlot: unsupported register class"));
}

void MCS51InstrInfo::loadRegFromStackSlot(MachineBasicBlock &MBB,
                                          MachineBasicBlock::iterator MI,
                                          Register DestReg, int FrameIdx,
                                          const TargetRegisterClass *RC,
                                          const TargetRegisterInfo *TRI,
                                          Register VReg) const {
  (void)TRI;
  (void)VReg;

  const DebugLoc DL = MI != MBB.end() ? MI->getDebugLoc() : DebugLoc();
  MachineFunction &MF = *MBB.getParent();
  const MachineFrameInfo &MFI = MF.getFrameInfo();
  auto *MMO = MF.getMachineMemOperand(
      MachinePointerInfo::getFixedStack(MF, FrameIdx),
      MachineMemOperand::MOLoad, MFI.getObjectSize(FrameIdx),
      MFI.getObjectAlign(FrameIdx));

  if (RC == &MCS51::ACCRegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::LD_A_FI), DestReg)
        .addFrameIndex(FrameIdx)
        .addMemOperand(MMO);
    return;
  }

  if (RC == &MCS51::RN8RegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::LD_RN8_FI), DestReg)
        .addFrameIndex(FrameIdx)
        .addMemOperand(MMO);
    return;
  }

  if (RC == &MCS51::GR8RegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::LD_GR8_FI), DestReg)
        .addFrameIndex(FrameIdx)
        .addMemOperand(MMO);
    return;
  }

  if (RC == &MCS51::GR16RegClass) {
    BuildMI(MBB, MI, DL, get(MCS51::LD_GR16_FI), DestReg)
        .addFrameIndex(FrameIdx)
        .addMemOperand(MMO);
    return;
  }

  report_fatal_error(
      Twine("MCS51: loadRegFromStackSlot: unsupported register class"));
}
