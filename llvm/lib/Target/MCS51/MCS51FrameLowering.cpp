#include "MCS51FrameLowering.h"

#include "MCS51InstrInfo.h"
#include "MCTargetDesc/MCS51MCTargetDesc.h"
#include "llvm/CodeGen/MachineFrameInfo.h"
#include "llvm/CodeGen/MachineFunction.h"
#include "llvm/CodeGen/MachineInstrBuilder.h"
#include "llvm/IR/Function.h"
#include "llvm/Support/ErrorHandling.h"

using namespace llvm;

namespace {

static constexpr uint8_t ISRSaveAddrs[] = {
    0xD0, 0xE0, 0xF0, 0x00, 0x01, 0x02, 0x03,
    0x04, 0x05, 0x06, 0x07, 0x82, 0x83,
};

static bool isInterruptHandler(const MachineFunction &MF) {
  return MF.getFunction().hasFnAttribute("interrupt");
}

static void emitDirectPush(MachineBasicBlock &MBB,
                           MachineBasicBlock::iterator InsertPt,
                           const DebugLoc &DL, const TargetInstrInfo &TII,
                           unsigned DirectAddr, MachineInstr::MIFlag Flag) {
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::PUSH_DIR))
      .addImm(DirectAddr)
      .setMIFlag(Flag);
}

static void emitDirectPop(MachineBasicBlock &MBB,
                          MachineBasicBlock::iterator InsertPt,
                          const DebugLoc &DL, const TargetInstrInfo &TII,
                          unsigned DirectAddr, MachineInstr::MIFlag Flag) {
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::POP_DIR))
      .addImm(DirectAddr)
      .setMIFlag(Flag);
}

static void emitISRSave(MachineBasicBlock &MBB,
                        MachineBasicBlock::iterator InsertPt,
                        const DebugLoc &DL, const TargetInstrInfo &TII) {
  for (uint8_t DirectAddr : ISRSaveAddrs)
    emitDirectPush(MBB, InsertPt, DL, TII, DirectAddr,
                   MachineInstr::FrameSetup);
}

static void emitISRRestore(MachineBasicBlock &MBB,
                           MachineBasicBlock::iterator InsertPt,
                           const DebugLoc &DL, const TargetInstrInfo &TII) {
  for (auto It = std::rbegin(ISRSaveAddrs); It != std::rend(ISRSaveAddrs); ++It)
    emitDirectPop(MBB, InsertPt, DL, TII, *It, MachineInstr::FrameDestroy);
}

static void emitSPAdjust(MachineBasicBlock &MBB,
                         MachineBasicBlock::iterator InsertPt,
                         const DebugLoc &DL, const TargetInstrInfo &TII,
                         unsigned SPDirectAddr, unsigned BDirectAddr,
                         int Adjustment, MachineInstr::MIFlag Flag,
                         bool PreserveA) {
  // MCS51 has no arithmetic on SP directly, so materialize the updated SP in A
  // and write it back through the direct SP SFR. When PreserveA is set (the
  // epilogue case), borrow the reserved B SFR as a scratch byte so the i8
  // return value in A survives until RET.
  if (Adjustment == 0)
    return;

  if (PreserveA)
    BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_DIR_A))
        .addImm(BDirectAddr)
        .addReg(MCS51::A)
        .setMIFlag(Flag);

  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A)
      .addImm(SPDirectAddr)
      .setMIFlag(Flag);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::ADD_A_IMM8), MCS51::A)
      .addReg(MCS51::A)
      .addImm(Adjustment)
      .setMIFlag(Flag);
  BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_DIR_A))
      .addImm(SPDirectAddr)
      .addReg(MCS51::A)
      .setMIFlag(Flag);

  if (PreserveA)
    BuildMI(MBB, InsertPt, DL, TII.get(MCS51::MOV_A_DIR), MCS51::A)
        .addImm(BDirectAddr)
        .setMIFlag(Flag);
}

static MachineBasicBlock::iterator getFrameInsertPt(MachineBasicBlock &MBB,
                                                    bool IsPrologue) {
  if (!IsPrologue)
    return MBB.getFirstTerminator();

  MachineBasicBlock::iterator InsertPt = MBB.begin();
  while (InsertPt != MBB.end() && InsertPt->isMetaInstruction())
    ++InsertPt;
  return InsertPt;
}

static bool needsFrameAdjust(uint64_t StackSize, bool IsInterrupt) {
  if (StackSize == 0 && !IsInterrupt)
    return false;
  if (StackSize >= 256)
    report_fatal_error(
        "MCS51: stack frames must fit in the 8-bit stack pointer");
  return true;
}

static void emitFrameAdjust(MachineFunction &MF, MachineBasicBlock &MBB,
                            bool IsPrologue) {
  MachineFrameInfo &MFI = MF.getFrameInfo();
  const uint64_t StackSize = MFI.getStackSize();
  const bool IsInterrupt = isInterruptHandler(MF);
  if (!needsFrameAdjust(StackSize, IsInterrupt))
    return;

  const auto &TII = *MF.getSubtarget().getInstrInfo();
  const auto &TRI = *MF.getSubtarget().getRegisterInfo();
  const unsigned SPDirectAddr = TRI.getEncodingValue(MCS51::SP);
  const unsigned BDirectAddr = TRI.getEncodingValue(MCS51::B);
  const DebugLoc DL;
  MachineBasicBlock::iterator InsertPt = getFrameInsertPt(MBB, IsPrologue);
  const MachineInstr::MIFlag Flag =
      IsPrologue ? MachineInstr::FrameSetup : MachineInstr::FrameDestroy;

  if (IsInterrupt && IsPrologue)
    emitISRSave(MBB, InsertPt, DL, TII);

  const int Adjustment =
      IsPrologue ? static_cast<int>(StackSize) : -static_cast<int>(StackSize);
  emitSPAdjust(MBB, InsertPt, DL, TII, SPDirectAddr, BDirectAddr, Adjustment,
               Flag, !IsPrologue);

  if (IsInterrupt && !IsPrologue)
    emitISRRestore(MBB, InsertPt, DL, TII);
}

} // namespace

MCS51FrameLowering::MCS51FrameLowering()
    : TargetFrameLowering(StackGrowsUp, Align(1), 1) {}

void MCS51FrameLowering::emitPrologue(MachineFunction &MF,
                                      MachineBasicBlock &MBB) const {
  emitFrameAdjust(MF, MBB, true);
}

void MCS51FrameLowering::emitEpilogue(MachineFunction &MF,
                                      MachineBasicBlock &MBB) const {
  emitFrameAdjust(MF, MBB, false);
}

bool MCS51FrameLowering::hasFP(const MachineFunction &MF) const {
  (void)MF;
  return false;
}

StackOffset
MCS51FrameLowering::getFrameIndexReference(const MachineFunction &MF, int FI,
                                           Register &FrameReg) const {
  const MachineFrameInfo &MFI = MF.getFrameInfo();
  FrameReg = MCS51::SP;
  return StackOffset::getFixed(MFI.getObjectOffset(FI) - MFI.getStackSize() +
                               MFI.getOffsetAdjustment());
}
