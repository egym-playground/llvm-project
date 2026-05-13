//===-- MCS51InstrInfo.td - MCS51 Instruction defs -----------*- tablegen -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

include "MCS51InstrFormats.td"

// ---- Custom SDNodes ----
def SDT_MCS51CallSeqStart : SDCallSeqStart<[SDTCisVT<0, i16>, SDTCisVT<1, i16>]>;
def SDT_MCS51CallSeqEnd : SDCallSeqEnd<[SDTCisVT<0, i16>, SDTCisVT<1, i16>]>;
def SDT_MCS51Br : SDTypeProfile<0, 1, [SDTCisVT<0, OtherVT>]>;
def SDT_MCS51Call : SDTypeProfile<0, -1, [SDTCisVT<0, i16>]>;

def MCS51callseq_start : SDNode<"ISD::CALLSEQ_START", SDT_MCS51CallSeqStart,
                               [SDNPHasChain, SDNPOutGlue]>;
def MCS51callseq_end : SDNode<"ISD::CALLSEQ_END", SDT_MCS51CallSeqEnd,
                             [SDNPHasChain, SDNPOptInGlue, SDNPOutGlue]>;
def MCS51ret : SDNode<"MCS51ISD::RET_FLAG", SDTNone,
                      [SDNPHasChain, SDNPOptInGlue, SDNPVariadic]>;
def MCS51reti : SDNode<"MCS51ISD::RETI_GLUE", SDTNone,
                       [SDNPHasChain, SDNPOptInGlue, SDNPVariadic]>;
def MCS51call : SDNode<"MCS51ISD::CALL", SDT_MCS51Call,
                       [SDNPHasChain, SDNPOptInGlue, SDNPOutGlue, SDNPVariadic]>;
def MCS51call_ind : SDNode<"MCS51ISD::CALL_IND", SDTNone,
                           [SDNPHasChain, SDNPOptInGlue, SDNPOutGlue,
                            SDNPVariadic]>;
def MCS51br : SDNode<"MCS51ISD::BR", SDT_MCS51Br, [SDNPHasChain]>;
def MCS51brind : SDNode<"MCS51ISD::BRIND", SDTNone, [SDNPHasChain]>;
def MCS51brcond_eqz : SDNode<"MCS51ISD::BRCOND_EQZ", SDT_MCS51Br,
                             [SDNPHasChain, SDNPInGlue]>;
def MCS51brcond_nez : SDNode<"MCS51ISD::BRCOND_NEZ", SDT_MCS51Br,
                             [SDNPHasChain, SDNPInGlue]>;
def MCS51brcond_c : SDNode<"MCS51ISD::BRCOND_C", SDT_MCS51Br,
                           [SDNPHasChain, SDNPInGlue]>;
def MCS51brcond_nc : SDNode<"MCS51ISD::BRCOND_NC", SDT_MCS51Br,
                            [SDNPHasChain, SDNPInGlue]>;
def SDT_MCS51Cmp : SDTypeProfile<0, 1, [SDTCisInt<0>]>;
def SDT_MCS51CmpBr : SDTypeProfile<0, 2, [SDTCisInt<0>, SDTCisVT<1, OtherVT>]>;
def MCS51brcond_slt : SDNode<"MCS51ISD::BRCOND_SLT", SDT_MCS51CmpBr,
                              [SDNPHasChain, SDNPInGlue]>;
def MCS51brcond_nslt : SDNode<"MCS51ISD::BRCOND_NSLT", SDT_MCS51CmpBr,
                               [SDNPHasChain, SDNPInGlue]>;
def MCS51clrc : SDNode<"MCS51ISD::CLR_C", SDTNone,
                       [SDNPOptInGlue, SDNPOutGlue]>;
def MCS51cmp : SDNode<"MCS51ISD::CMP", SDT_MCS51Cmp,
                      [SDNPOptInGlue, SDNPOutGlue]>;

// ---- Operands ----
def imm8_neg_XFORM : SDNodeXForm<imm, [{
  return CurDAG->getTargetConstant(-N->getAPIntValue(), SDLoc(N), MVT::i8);
}]>;

def imm8_neg : PatLeaf<(imm), [{
  return N->getSExtValue() < 0 && isInt<8>(-N->getSExtValue());
}], imm8_neg_XFORM>;

def imm8 : Operand<i8>;
def imm16 : Operand<i16>;
def fi16 : Operand<i16>;
def pcrel8 : Operand<OtherVT>;
def addr16 : Operand<OtherVT>;
def call16 : Operand<i16>;

def direct_addr : Operand<i8>, ImmLeaf<i8, [{
  return isUInt<8>(Imm);
}]>;

// ---- Instructions ----

class MCS51AccTwoOpInst<string Mnemonic, dag SrcPattern, dag Ins>
    : MCS51Inst<(outs ACC:$dst), Ins, Mnemonic, [(set ACC:$dst, SrcPattern)]> {
  let Constraints = "$src = $dst";
}

class MCS51AccTwoOpPseudo<dag SrcPattern, dag Ins>
    : MCS51Pseudo<(outs ACC:$dst), Ins, "", [(set ACC:$dst, SrcPattern)]> {
  let Constraints = "$src = $dst";
}

// MOV A, #imm8 — opcode 0x74
def MOV_A_IMM8 : MCS51Inst<
    (outs ACC:$dst),
    (ins imm8:$src),
    "mov\ta, #$src",
    [(set ACC:$dst, (i8 imm:$src))]
>;

// ADD A, #imm8 — opcode 0x24
let Defs = [PSW] in {
def ADD_A_IMM8 : MCS51AccTwoOpInst<
    "add\ta, #$imm",
    (add ACC:$src, (i8 imm:$imm)),
    (ins ACC:$src, imm8:$imm)
>;

// ADD A, Rn — opcodes 0x28-0x2F
def ADD_A_REG : MCS51AccTwoOpInst<
    "add\ta, $rn",
    (add ACC:$src, RN8:$rn),
    (ins ACC:$src, RN8:$rn)
>;
}

// ADD with carry (for multi-byte arithmetic)
let Defs = [PSW], Uses = [PSW] in {
  def ADDC_A_IMM8 : MCS51Inst<
    (outs ACC:$dst), (ins ACC:$src, imm8:$imm),
    "addc\ta, #$imm",
    []
  > {
    let Constraints = "$src = $dst";
  }
  def ADDC_A_RN : MCS51Inst<
    (outs ACC:$dst), (ins ACC:$src, RN8:$rn),
    "addc\ta, $rn",
    []
  > {
    let Constraints = "$src = $dst";
  }
}

// Arithmetic subtraction expands post-RA to CLR C followed by SUBB.
let Defs = [PSW] in {
def SUB_A_IMM8 : MCS51AccTwoOpPseudo<
    (sub ACC:$src, (i8 imm:$imm)),
    (ins ACC:$src, imm8:$imm)
>;

// Arithmetic subtraction expands post-RA to CLR C followed by SUBB.
def SUB_A_REG : MCS51AccTwoOpPseudo<
    (sub ACC:$src, RN8:$rn),
    (ins ACC:$src, RN8:$rn)
>;
}

let Defs = [PSW], Uses = [PSW] in {
// SUBB A, #imm8 — opcode 0x94
def SUBB_A_IMM8 : MCS51Inst<
    (outs ACC:$dst),
    (ins ACC:$src, imm8:$imm),
    "subb\ta, #$imm",
    []
> {
  let Constraints = "$src = $dst";
}

// SUBB A, Rn — opcodes 0x98-0x9F
def SUBB_A_REG : MCS51Inst<
    (outs ACC:$dst),
    (ins ACC:$src, RN8:$rn),
    "subb\ta, $rn",
    []
> {
  let Constraints = "$src = $dst";
}

}

// Compare-only SUBB still consumes PSW because CY is the borrow-in.
let Defs = [PSW], Uses = [A, PSW] in {
def SUBB_CMP_IMM8 : MCS51Inst<
    (outs),
    (ins imm8:$imm),
    "subb\ta, #$imm",
    [(MCS51cmp (i8 imm:$imm))]
>;

def SUBB_CMP_REG : MCS51Inst<
    (outs),
    (ins RN8:$rn),
    "subb\ta, $rn",
    [(MCS51cmp RN8:$rn)]
>;
}

// ANL A, #imm8 — opcode 0x54
def ANL_A_IMM8 : MCS51AccTwoOpInst<
    "anl\ta, #$imm",
    (and ACC:$src, (i8 imm:$imm)),
    (ins ACC:$src, imm8:$imm)
>;

// ANL A, Rn — opcodes 0x58-0x5F
def ANL_A_REG : MCS51AccTwoOpInst<
    "anl\ta, $rn",
    (and ACC:$src, RN8:$rn),
    (ins ACC:$src, RN8:$rn)
>;

// ORL A, #imm8 — opcode 0x44
def ORL_A_IMM8 : MCS51AccTwoOpInst<
    "orl\ta, #$imm",
    (or ACC:$src, (i8 imm:$imm)),
    (ins ACC:$src, imm8:$imm)
>;

// ORL A, Rn — opcodes 0x48-0x4F
def ORL_A_REG : MCS51AccTwoOpInst<
    "orl\ta, $rn",
    (or ACC:$src, RN8:$rn),
    (ins ACC:$src, RN8:$rn)
>;

// XRL A, #imm8 — opcode 0x64
def XRL_A_IMM8 : MCS51AccTwoOpInst<
    "xrl\ta, #$imm",
    (xor ACC:$src, (i8 imm:$imm)),
    (ins ACC:$src, imm8:$imm)
>;

// XRL A, Rn — opcodes 0x68-0x6F
def XRL_A_REG : MCS51AccTwoOpInst<
    "xrl\ta, $rn",
    (xor ACC:$src, RN8:$rn),
    (ins ACC:$src, RN8:$rn)
>;

// INC A — opcode 0x04
def INC_A : MCS51AccTwoOpInst<
    "inc\ta",
    (add ACC:$src, (i8 1)),
    (ins ACC:$src)
>;

// DEC A — opcode 0x14
def DEC_A : MCS51AccTwoOpInst<
    "dec\ta",
    (sub ACC:$src, (i8 1)),
    (ins ACC:$src)
>;

// MUL AB — opcode 0xA4
let Defs = [A, B, PSW], Uses = [A, B] in
def MUL_AB : MCS51Inst<
    (outs),
    (ins),
    "mul\tab",
    []
>;

// DIV AB — opcode 0x84
let Defs = [A, B, PSW], Uses = [A, B] in
def DIV_AB : MCS51Inst<
    (outs),
    (ins),
    "div\tab",
    []
>;

// Lower i8 mul/udiv/urem through native AB instructions after register
// allocation so the generic selector can stay in virtual-register space.
def MUL8_GR8 : MCS51Pseudo<
    (outs GR8:$dst),
    (ins GR8:$lhs, GR8:$rhs),
    "",
    [(set GR8:$dst, (mul GR8:$lhs, GR8:$rhs))]
>;

def UDIV8_GR8 : MCS51Pseudo<
    (outs GR8:$dst),
    (ins GR8:$lhs, GR8:$rhs),
    "",
    [(set GR8:$dst, (udiv GR8:$lhs, GR8:$rhs))]
>;

def UREM8_GR8 : MCS51Pseudo<
    (outs GR8:$dst),
    (ins GR8:$lhs, GR8:$rhs),
    "",
    [(set GR8:$dst, (urem GR8:$lhs, GR8:$rhs))]
>;

// MOV A, Rn — opcodes 0xE8-0xEF
def MOV_A_REG : MCS51Inst<
    (outs ACC:$dst),
    (ins RN8:$src),
    "mov\ta, $src",
    []
>;

// MOV Rn, A — opcodes 0xF8-0xFF
def MOV_REG_A : MCS51Inst<
    (outs RN8:$dst),
    (ins ACC:$src),
    "mov\t$dst, a",
    []
>;

// MOV A, @R0 — opcode 0xE6
def MOV_A_IND_R0 : MCS51Inst<
    (outs ACC:$dst),
    (ins),
    "mov\ta, @r0",
    []
> {
  let Uses = [R0];
  let mayLoad = 1;
}

// MOV A, @R1 — opcode 0xE7
def MOV_A_IND_R1 : MCS51Inst<
    (outs ACC:$dst),
    (ins),
    "mov\ta, @r1",
    []
> {
  let Uses = [R1];
  let mayLoad = 1;
}

// MOV @R0, A — opcode 0xF6
def MOV_IND_R0_A : MCS51Inst<
    (outs),
    (ins ACC:$src),
    "mov\t@r0, a",
    []
> {
  let Uses = [R0];
  let mayStore = 1;
}

// MOV @R1, A — opcode 0xF7
def MOV_IND_R1_A : MCS51Inst<
    (outs),
    (ins ACC:$src),
    "mov\t@r1, a",
    []
> {
  let Uses = [R1];
  let mayStore = 1;
}

// MOV A, direct — opcode 0xE5 addr
def MOV_A_DIR : MCS51Inst<
    (outs ACC:$dst),
    (ins direct_addr:$addr),
    "mov\ta, $addr",
    []
> {
  let mayLoad = 1;
}

// MOV direct, A — opcode 0xF5 addr
def MOV_DIR_A : MCS51Inst<
    (outs),
    (ins direct_addr:$addr, ACC:$src),
    "mov\t$addr, a",
    []
> {
  let mayStore = 1;
}

// MOV direct, Rn — opcodes 0x88-0x8F addr
def MOV_DIR_RN8 : MCS51Inst<
    (outs),
    (ins direct_addr:$addr, RN8:$src),
    "mov\t$addr, $src",
    []
> {
  let mayStore = 1;
}

// PUSH direct — opcode 0xC0 addr
// PUSH reads the source byte, increments SP, and stores to internal RAM.
def PUSH_DIR : MCS51Inst<
    (outs),
    (ins imm8:$addr),
    "push\t$addr",
    []
> {
  let hasSideEffects = 1;
  let mayLoad = 1;
  let mayStore = 1;
}

// POP direct — opcode 0xD0 addr
// POP loads the top stack byte into the destination direct address and
// decrements SP.
def POP_DIR : MCS51Inst<
    (outs),
    (ins imm8:$addr),
    "pop\t$addr",
    []
> {
  let hasSideEffects = 1;
  let mayLoad = 1;
  let mayStore = 1;
}

// Pseudo load/store through a frame index. These are expanded during
// eliminateFrameIndex into SP-relative address materialization plus @R0 access.
def LD_A_FI : MCS51Pseudo<
    (outs ACC:$dst),
    (ins fi16:$addr),
    "",
    []
> {
  let mayLoad = 1;
}

def LD_RN8_FI : MCS51Pseudo<
    (outs RN8:$dst),
    (ins fi16:$addr),
    "",
    []
> {
  let mayLoad = 1;
}

def LD_GR8_FI : MCS51Pseudo<
    (outs GR8:$dst),
    (ins fi16:$addr),
    "",
    []
> {
  let mayLoad = 1;
}

def LD_GR16_FI : MCS51Pseudo<
    (outs GR16:$dst),
    (ins fi16:$addr),
    "",
    []
> {
  let mayLoad = 1;
}

def ST_FI_A : MCS51Pseudo<
    (outs),
    (ins fi16:$addr, ACC:$src),
    "",
    []
> {
  let mayStore = 1;
}

def ST_FI_RN8 : MCS51Pseudo<
    (outs),
    (ins fi16:$addr, RN8:$src),
    "",
    []
> {
  let mayStore = 1;
}

def ST_FI_GR8 : MCS51Pseudo<
    (outs),
    (ins fi16:$addr, GR8:$src),
    "",
    []
> {
  let mayStore = 1;
}

def ST_FI_GR16 : MCS51Pseudo<
    (outs),
    (ins fi16:$addr, GR16:$src),
    "",
    []
> {
  let mayStore = 1;
}

// MOV DPTR, #data16 — opcode 0x90 imm_hi imm_lo
def MOV_DPTR_IMM16 : MCS51Inst<
    (outs GR16:$dst),
    (ins imm16:$imm),
    "mov\tdptr, #$imm",
    [(set GR16:$dst, (i16 imm:$imm))]
>;

// INC DPTR — opcode 0xA3
def INC_DPTR : MCS51Inst<
    (outs GR16:$dst),
    (ins GR16:$src),
    "inc\tdptr",
    [(set GR16:$dst, (add GR16:$src, (i16 1)))]
>;

// MOVX A, @DPTR — opcode 0xE0
def MOVX_A_DPTR : MCS51Inst<
    (outs ACC:$dst),
    (ins GR16:$ptr),
    "movx\ta, @dptr",
    [(set ACC:$dst, (i8 (load (i16 GR16:$ptr))))]
>;

// MOVX @DPTR, A — opcode 0xF0
def MOVX_DPTR_A : MCS51Inst<
    (outs),
    (ins GR16:$ptr, ACC:$src),
    "movx\t@dptr, a",
    [(store (i8 ACC:$src), (i16 GR16:$ptr))]
>;

def : Pat<(add ACC:$src, imm8_neg:$imm),
          (SUB_A_IMM8 ACC:$src, imm8_neg:$imm)>;
def : Pat<(add ACC:$src, (i8 -1)), (DEC_A ACC:$src)>;
def : Pat<(i8 (load (i16 (zext R0)))), (MOV_A_IND_R0)>;
def : Pat<(i8 (load (i16 (zext R1)))), (MOV_A_IND_R1)>;
def : Pat<(store ACC:$src, (i16 (zext R0))), (MOV_IND_R0_A ACC:$src)>;
def : Pat<(store ACC:$src, (i16 (zext R1))), (MOV_IND_R1_A ACC:$src)>;

let Defs = [SP], Uses = [SP] in {
def ADJCALLSTACKDOWN : MCS51Pseudo<
    (outs), (ins imm16:$amt, imm16:$amt2), "", [(MCS51callseq_start timm:$amt, timm:$amt2)]
>;

def ADJCALLSTACKUP : MCS51Pseudo<
    (outs), (ins imm16:$amt1, imm16:$amt2), "", [(MCS51callseq_end timm:$amt1, timm:$amt2)]
>;

def PUSH_GR8 : MCS51Pseudo<
    (outs), (ins GR8:$src), "", []
> {
  let hasSideEffects = 1;
}
}

let Defs = [SP, A, B], Uses = [SP, A] in
def ADJSP_IMM8 : MCS51Pseudo<
    (outs), (ins imm8:$amt), "", []
> {
  let hasSideEffects = 1;
  // Expansion clobbers B (SFR 0xF0) as a scratch to save/restore A while
  // modifying SP.  Annotate so the register allocator does not keep a live
  // value in B across this pseudo.
  let Defs = [B];
}

// LJMP addr16 — opcode 0x02 addr_hi addr_lo
def LJMP : MCS51Inst<
    (outs), (ins addr16:$target), "ljmp\t$target", []
> {
  let isBranch = 1;
  let isTerminator = 1;
  let isBarrier = 1;
}

// LCALL addr16 — opcode 0x12 addr_hi addr_lo
let Defs = [SP, PSW, A, B, DPTR, R0, R1, R2, R3, R4, R5, R6, R7], Uses = [SP] in
def LCALL : MCS51Inst<
    (outs), (ins call16:$target), "lcall\t$target", []
> {
  let hasSideEffects = 1;
  let isCall = 1;
}

// JMP @A+DPTR — opcode 0x73
let Uses = [A, DPTR] in
 def JMP_ADPTR : MCS51Inst<
     (outs), (ins), "jmp\t@a+dptr", []
 > {
   let isBranch = 1;
   let isTerminator = 1;
   let isBarrier = 1;
 }

let Uses = [R6, R7], Defs = [A, DPTR] in
 def BRIND_R67 : MCS51Pseudo<
     (outs), (ins), "", [(MCS51brind)]
 > {
   let isBranch = 1;
   let isTerminator = 1;
   let isBarrier = 1;
 }

let Defs = [SP, PSW, A, DPTR, R0, R1, R2, R3, R4, R5, R6, R7],
    Uses = [SP, R6, R7] in
 def CALL_IND_R67 : MCS51Pseudo<
     (outs), (ins), "", [(MCS51call_ind)]
 > {
   let hasSideEffects = 1;
   let isCall = 1;
 }

// JZ rel — opcode 0x60 rel8
def JZ : MCS51Inst<
    (outs), (ins pcrel8:$target), "jz\t$target", []
> {
  let Uses = [A];
  let isBranch = 1;
  let isTerminator = 1;
}

// JNZ rel — opcode 0x70 rel8
def JNZ : MCS51Inst<
    (outs), (ins pcrel8:$target), "jnz\t$target", []
> {
  let Uses = [A];
  let isBranch = 1;
  let isTerminator = 1;
}

// JC rel — opcode 0x40 rel8
let Uses = [PSW] in
 def JC : MCS51Inst<
     (outs), (ins pcrel8:$target), "jc\t$target", [(MCS51brcond_c bb:$target)]
 > {
   let isBranch = 1;
   let isTerminator = 1;
 }

// JNC rel — opcode 0x50 rel8
let Uses = [PSW] in
 def JNC : MCS51Inst<
     (outs), (ins pcrel8:$target), "jnc\t$target",
     [(MCS51brcond_nc bb:$target)]
 > {
   let isBranch = 1;
   let isTerminator = 1;
 }

// JB bit, rel — opcode 0x20 bit rel8
 def JB_BIT : MCS51Inst<
     (outs), (ins imm8:$bit_addr, pcrel8:$target), "jb\t$bit_addr, $target", []
 > {
   let Size = 3;
   let isBranch = 1;
   let isTerminator = 1;
 }

// JNB bit, rel — opcode 0x30 bit rel8
 def JNB_BIT : MCS51Inst<
     (outs), (ins imm8:$bit_addr, pcrel8:$target), "jnb\t$bit_addr, $target", []
 > {
   let Size = 3;
   let isBranch = 1;
   let isTerminator = 1;
 }

let usesCustomInserter = 1, Defs = [A, PSW], Uses = [A, PSW] in {
def BRCOND_SLT_IMM8 : MCS51Pseudo<
    (outs), (ins imm8:$rhs, pcrel8:$target), "",
    [(MCS51brcond_slt (i8 imm:$rhs), bb:$target)]
> {
  let isBranch = 1;
  let isTerminator = 1;
}

def BRCOND_SLT_REG : MCS51Pseudo<
    (outs), (ins RN8:$rhs, pcrel8:$target), "",
    [(MCS51brcond_slt RN8:$rhs, bb:$target)]
> {
  let isBranch = 1;
  let isTerminator = 1;
}

def BRCOND_NSLT_IMM8 : MCS51Pseudo<
    (outs), (ins imm8:$rhs, pcrel8:$target), "",
    [(MCS51brcond_nslt (i8 imm:$rhs), bb:$target)]
> {
  let isBranch = 1;
  let isTerminator = 1;
}

def BRCOND_NSLT_REG : MCS51Pseudo<
    (outs), (ins RN8:$rhs, pcrel8:$target), "",
    [(MCS51brcond_nslt RN8:$rhs, bb:$target)]
> {
  let isBranch = 1;
  let isTerminator = 1;
}
}

// CLR C — opcode 0xC3
let Defs = [PSW] in
 def CLR_C : MCS51Inst<
     (outs), (ins), "clr\tc", [(MCS51clrc), (implicit PSW)]
 > {
   let hasSideEffects = 1;
 }

// CJNE A, #imm8, rel — opcode 0xB4 imm8 rel8
def CJNE_A_IMM : MCS51Inst<
    (outs), (ins ACC:$src, imm8:$imm, pcrel8:$target),
    "cjne\ta, #$imm, $target", []
> {
  let isBranch = 1;
  let isTerminator = 1;
}

def : Pat<(MCS51br bb:$target), (LJMP addr16:$target)>;
def : Pat<(MCS51call (i16 tglobaladdr:$target)), (LCALL tglobaladdr:$target)>;
def : Pat<(MCS51call (i16 texternalsym:$target)), (LCALL texternalsym:$target)>;
def : Pat<(MCS51brcond_eqz bb:$target), (JZ pcrel8:$target)>;
def : Pat<(MCS51brcond_nez bb:$target), (JNZ pcrel8:$target)>;
def : Pat<(addc i8:$src, imm:$imm), (ADD_A_IMM8 i8:$src, imm:$imm)>;
def : Pat<(adde i8:$src, imm:$imm), (ADDC_A_IMM8 i8:$src, imm:$imm)>;
def : Pat<(addc i8:$src, RN8:$rn), (ADD_A_REG i8:$src, RN8:$rn)>;
def : Pat<(adde i8:$src, RN8:$rn), (ADDC_A_RN i8:$src, RN8:$rn)>;
def : Pat<(sube i8:$src, imm:$imm), (SUBB_A_IMM8 i8:$src, imm:$imm)>;
def : Pat<(sube i8:$src, RN8:$rn), (SUBB_A_REG i8:$src, RN8:$rn)>;

// RET — opcode 0x22
def RET : MCS51Inst<
    (outs), (ins), "ret",
    [(MCS51ret)]
> {
  let isReturn = 1;
  let isTerminator = 1;
  let isBarrier = 1;
}

// RETI — opcode 0x32
// Returns from an interrupt handler and re-enables interrupts.
def RETI : MCS51Inst<(outs), (ins), "reti", [(MCS51reti)]> {
  let isReturn = 1;
  let isTerminator = 1;
  let isBarrier = 1;
  let hasCtrlDep = 1;
}
