//===-- MCS51RegisterInfo.td - MCS51 Register defs ---------*- tablegen -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

class MCS51Reg<bits<16> num, string name, list<Register> subregs = [],
               list<string> altNames = []> : Register<name, altNames> {
  let HWEncoding = num;
  let Namespace = "MCS51";
  let SubRegs = subregs;
}

let Namespace = "MCS51" in {
  def sub_lo : SubRegIndex<8>;
  def sub_hi : SubRegIndex<8, 8>;
}

// ---- 8-bit registers ----
def A   : MCS51Reg<0xE0, "a">;   // ACC SFR address 0xE0
def B   : MCS51Reg<0xF0, "b">;   // B SFR address 0xF0
def R0  : MCS51Reg<0x00, "r0">;  // Register bank 0, position 0
def R1  : MCS51Reg<0x01, "r1">;
def R2  : MCS51Reg<0x02, "r2">;
def R3  : MCS51Reg<0x03, "r3">;
def R4  : MCS51Reg<0x04, "r4">;
def R5  : MCS51Reg<0x05, "r5">;
def R6  : MCS51Reg<0x06, "r6">;
def R7  : MCS51Reg<0x07, "r7">;
def SP  : MCS51Reg<0x81, "sp">;
def PSW : MCS51Reg<0xD0, "psw">;
def DPL : MCS51Reg<0x82, "dpl">;
def DPH : MCS51Reg<0x83, "dph">;

// ---- 16-bit DPTR pair ----
// DPTR has no single-byte SFR address; use sentinel 0xFF.
// The encoder must handle DPTR-targeting instructions by opcode, not HWEncoding.
let SubRegIndices = [sub_hi, sub_lo], CoveredBySubRegs = 1 in
  def DPTR : MCS51Reg<0xFF, "dptr", [DPH, DPL]>;

// ---- Register classes ----
// Single-register class for the accumulator (return value, MOV A instructions)
def ACC : RegisterClass<"MCS51", [i8], 8, (add A)>;

def RN8 : RegisterClass<"MCS51", [i8], 8,
                        (add R0, R1, R2, R3, R4, R5, R6, R7)>;

def GR8 : RegisterClass<"MCS51", [i8], 8,
                        (add A, B, R2, R3, R4, R5, R6, R7, R0, R1)>;

def GR16 : RegisterClass<"MCS51", [i16], 8, (add DPTR)>;

def SPReg : RegisterClass<"MCS51", [i8], 8, (add SP)> {
  let isAllocatable = 0;
}

def PSWReg : RegisterClass<"MCS51", [i8], 8, (add PSW)> {
  let isAllocatable = 0;
}
