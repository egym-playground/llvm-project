//===-- MCS51CallingConv.td - Calling Conventions for MCS51 -*- tablegen -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

// --- Return values ---
// <=8-bit -> A
// 16-bit -> DPTR
def RetCC_MCS51 : CallingConv<[
  CCIfType<[i1, i8], CCAssignToReg<[A]>>,
  CCIfType<[i16], CCAssignToReg<[DPTR]>>
]>;

// --- Arguments ---
// First six 8-bit args in R2..R7
// 16-bit args use DPTR
// Pointer-like idata args use R0/R1
def CC_MCS51 : CallingConv<[
  CCIfPtr<CCCustom<"CC_MCS51_IdataPtr">>,
  CCIfType<[i1, i8], CCAssignToReg<[R2, R3, R4, R5, R6, R7]>>,
  CCIfType<[i16], CCAssignToReg<[DPTR]>>,
  CCIfPtr<CCAssignToStack<1, 1>>,
  CCIfType<[i8, i16], CCAssignToStack<1, 1>>
]>;

// No callee-saved registers (all caller-saved, per SDCC convention)
def CSR_MCS51 : CalleeSavedRegs<(add)>;
