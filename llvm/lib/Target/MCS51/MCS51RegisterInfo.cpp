#include "MCS51RegisterInfo.h"

#include "MCS51FrameLowering.h"
#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/CodeGen/MachineFrameInfo.h"
#include "llvm/CodeGen/MachineFunction.h"
#include "llvm/CodeGen/MachineInstrBuilder.h"
#include "llvm/CodeGen/TargetFrameLowering.h"
#include "llvm/CodeGen/TargetInstrInfo.h"
#include "llvm/CodeGen/TargetSubtargetInfo.h"
#include "llvm/Support/ErrorHandling.h"

using namespace llvm;

#define GET_REGINFO_TARGET_DESC
#include "MCS51GenRegisterInfo.inc"

namespace {

static void emitFrameAddressInScratch(MachineBasicBlock &MBB,
                                      MachineBasicBlock::iterator InsertPt,
                                      const DebugLoc &DL,
                                      const TargetInstrInfo &TII,
                                      unsigned SPDirectAddr,
                                      unsigned ScratchDirectAddr,
                                      Register ScratchReg, int Offset) {
  // PUSHing the scratch register grows the ascending stack by one byte before
  // we read SP, so use Offset - 1 to recover the original frame address.
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::PUSH_DIR)).addImm(ScratchDirectAddr);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A)
      .addImm(SPDirectAddr);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::ADD_A_IMM8), MCS51::A)
      .addReg(MCS51::A)
      .addImm(Offset - 1);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_REG_A), ScratchReg)
      .addReg(MCS51::A);
}

static void emitSavedAAndFrameAddress(MachineBasicBlock &MBB,
                                      MachineBasicBlock::iterator InsertPt,
                                      const DebugLoc &DL,
                                      const TargetInstrInfo &TII,
                                      unsigned SPDirectAddr,
                                      unsigned ScratchDirectAddr,
                                      Register ScratchReg,
                                      unsigned BDirectAddr, int Offset) {
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_DIR_A))
      .addImm(BDirectAddr)
      .addReg(MCS51::A);
  emitFrameAddressInScratch(MBB, InsertPt, DL, TII, SPDirectAddr,
                            ScratchDirectAddr, ScratchReg, Offset);
}

static void emitFrameLoadIntoReg(MachineBasicBlock &MBB,
                                 MachineBasicBlock::iterator InsertPt,
                                 const DebugLoc &DL,
                                 const TargetInstrInfo &TII,
                                 unsigned SPDirectAddr,
                                 unsigned R0DirectAddr,
                                 unsigned BDirectAddr, int Offset,
                                 Register DestReg) {
  const bool PreserveA = DestReg != MCS51::A;
  if (PreserveA)
    emitSavedAAndFrameAddress(MBB, InsertPt, DL, TII, SPDirectAddr,
                              R0DirectAddr, MCS51::R0, BDirectAddr, Offset);
  else
    emitFrameAddressInScratch(MBB, InsertPt, DL, TII, SPDirectAddr,
                              R0DirectAddr, MCS51::R0, Offset);

  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_IND_R0), MCS51::A);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::POP_DIR)).addImm(R0DirectAddr);
  if (PreserveA) {
    BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_REG_A), DestReg)
        .addReg(MCS51::A, RegState::Kill);
    BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A)
        .addImm(BDirectAddr);
  }
}

static void emitFrameStoreFromReg(MachineBasicBlock &MBB,
                                  MachineBasicBlock::iterator InsertPt,
                                  const DebugLoc &DL,
                                  const TargetInstrInfo &TII,
                                  unsigned SPDirectAddr,
                                  unsigned R0DirectAddr,
                                  unsigned R1DirectAddr,
                                  unsigned BDirectAddr, int Offset,
                                  Register SrcReg, bool IsKill) {
  if (SrcReg == MCS51::A) {
    emitSavedAAndFrameAddress(MBB, InsertPt, DL, TII, SPDirectAddr,
                              R0DirectAddr, MCS51::R0, BDirectAddr, Offset);
    BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A)
        .addImm(BDirectAddr);
    BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_IND_R0_A)).addReg(MCS51::A);
    BuildMI(MBB, InsertPt, DL, TII.get(MCS51::POP_DIR)).addImm(R0DirectAddr);
    return;
  }

  const bool UseR1Scratch = SrcReg == MCS51::R0;
  const unsigned ScratchDirectAddr = UseR1Scratch ? R1DirectAddr : R0DirectAddr;
  const Register ScratchReg = UseR1Scratch ? MCS51::R1 : MCS51::R0;
  const unsigned StoreOpcode = UseR1Scratch ? MCS51::MOV_IND_R1_A
                                            : MCS51::MOV_IND_R0_A;

  emitSavedAAndFrameAddress(MBB, InsertPt, DL, TII, SPDirectAddr,
                            ScratchDirectAddr, ScratchReg, BDirectAddr,
                            Offset);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_REG), MCS51::A)
      .addReg(SrcReg, getKillRegState(IsKill));
  BuildMI(MBB, InsertPt, DL, TII.get(StoreOpcode))
      .addReg(MCS51::A, RegState::Kill);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::POP_DIR)).addImm(ScratchDirectAddr);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A)
      .addImm(BDirectAddr);
}

} // namespace

MCS51RegisterInfo::MCS51RegisterInfo() : MCS51GenRegisterInfo(MCS51::A) {}

const uint16_t *
MCS51RegisterInfo::getCalleeSavedRegs(const MachineFunction *MF) const {
  return CSR_MCS51_SaveList;
}

BitVector MCS51RegisterInfo::getReservedRegs(const MachineFunction &MF) const {
  BitVector Reserved(getNumRegs());
  Reserved.set(MCS51::B);
  Reserved.set(MCS51::SP);
  Reserved.set(MCS51::PSW);
  return Reserved;
}

static bool isFrameLoadOpcode(unsigned Opcode) {
  return Opcode == MCS51::LD_A_FI || Opcode == MCS51::LD_RN8_FI ||
         Opcode == MCS51::LD_GR8_FI || Opcode == MCS51::LD_GR16_FI;
}

static bool isFrameStoreOpcode(unsigned Opcode) {
  return Opcode == MCS51::ST_FI_A || Opcode == MCS51::ST_FI_RN8 ||
         Opcode == MCS51::ST_FI_GR8 || Opcode == MCS51::ST_FI_GR16;
}

static void expandFrameLoadInstr(MachineInstr &Instr,
                                 MachineBasicBlock &MBB,
                                 MachineBasicBlock::iterator MI,
                                 const DebugLoc &DL,
                                 const TargetInstrInfo &TII,
                                 unsigned SPDirectAddr,
                                 unsigned R0DirectAddr,
                                 unsigned BDirectAddr, int Offset) {
  Register DestReg = Instr.getOperand(0).getReg();
  if (Instr.getOpcode() == MCS51::LD_GR16_FI || DestReg == MCS51::DPTR) {
    emitFrameLoadIntoReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                         BDirectAddr, Offset, MCS51::DPL);
    emitFrameLoadIntoReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                         BDirectAddr, Offset + 1, MCS51::DPH);
    return;
  }
  if (Instr.getOpcode() == MCS51::LD_RN8_FI) {
    emitFrameLoadIntoReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                         BDirectAddr, Offset, DestReg);
    return;
  }
  if (DestReg == MCS51::A || Instr.getOpcode() == MCS51::LD_A_FI) {
    emitFrameLoadIntoReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                         BDirectAddr, Offset, MCS51::A);
    return;
  }
  if (MCS51::RN8RegClass.contains(DestReg)) {
    emitFrameLoadIntoReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                         BDirectAddr, Offset, DestReg);
    return;
  }
  report_fatal_error("MCS51: unsupported physical reload destination register");
}

static void expandFrameStoreInstr(MachineInstr &Instr,
                                  MachineBasicBlock &MBB,
                                  MachineBasicBlock::iterator MI,
                                  const DebugLoc &DL,
                                  const TargetInstrInfo &TII,
                                  unsigned SPDirectAddr,
                                  unsigned R0DirectAddr,
                                  unsigned R1DirectAddr,
                                  unsigned BDirectAddr, int Offset) {
  Register SrcReg = Instr.getOperand(1).getReg();
  if (Instr.getOpcode() == MCS51::ST_FI_GR16 || SrcReg == MCS51::DPTR) {
    emitFrameStoreFromReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                          R1DirectAddr, BDirectAddr, Offset, MCS51::DPL,
                          Instr.getOperand(1).isKill());
    emitFrameStoreFromReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                          R1DirectAddr, BDirectAddr, Offset + 1, MCS51::DPH,
                          Instr.getOperand(1).isKill());
    return;
  }
  if (SrcReg == MCS51::A || Instr.getOpcode() == MCS51::ST_FI_A) {
    emitFrameStoreFromReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                          R1DirectAddr, BDirectAddr, Offset, MCS51::A,
                          Instr.getOperand(1).isKill());
    return;
  }
  if (MCS51::RN8RegClass.contains(SrcReg)) {
    emitFrameStoreFromReg(MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                          R1DirectAddr, BDirectAddr, Offset, SrcReg,
                          Instr.getOperand(1).isKill());
    return;
  }
  report_fatal_error("MCS51: unsupported physical spill source register");
}

bool MCS51RegisterInfo::eliminateFrameIndex(MachineBasicBlock::iterator MI,
                                            int SPAdj,
                                            unsigned FIOperandNum,
                                            RegScavenger *RS) const {
  (void)RS;
  if (SPAdj != 0)
    report_fatal_error("MCS51: frame indices with call-frame adjustment are not yet supported");

  MachineInstr &Instr = *MI;
  MachineBasicBlock &MBB = *Instr.getParent();
  MachineFunction &MF = *MBB.getParent();
  const auto &TFI = *MF.getSubtarget().getFrameLowering();
  const auto &TII = *MF.getSubtarget().getInstrInfo();

  Register FrameReg;
  const int FrameIndex = Instr.getOperand(FIOperandNum).getIndex();
  const int Offset = TFI.getFrameIndexReference(MF, FrameIndex, FrameReg).getFixed();
  if (FrameReg != MCS51::SP)
    report_fatal_error("MCS51: only SP-relative frame indices are supported");

  const unsigned SPDirectAddr = getEncodingValue(MCS51::SP);
  const unsigned R0DirectAddr = getEncodingValue(MCS51::R0);
  const unsigned R1DirectAddr = getEncodingValue(MCS51::R1);
  const unsigned BDirectAddr = getEncodingValue(MCS51::B);
  const DebugLoc DL = Instr.getDebugLoc();

  if (isFrameLoadOpcode(Instr.getOpcode())) {
    expandFrameLoadInstr(Instr, MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                         BDirectAddr, Offset);
    Instr.eraseFromParent();
    return true;
  }

  if (isFrameStoreOpcode(Instr.getOpcode())) {
    expandFrameStoreInstr(Instr, MBB, MI, DL, TII, SPDirectAddr, R0DirectAddr,
                          R1DirectAddr, BDirectAddr, Offset);
    Instr.eraseFromParent();
    return true;
  }

  report_fatal_error("MCS51: unsupported frame-index instruction");
}

Register MCS51RegisterInfo::getFrameRegister(const MachineFunction &MF) const {
  return MCS51::SP;
}
