//===-- MCS51.td - Describe the MCS51 Target Machine -------*- tablegen -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

include "llvm/Target/Target.td"

// C8051-specific features.
def FeatureC8051
    : SubtargetFeature<"c8051", "IsC8051", "true",
                       "Enable Silicon Labs C8051 family extensions">;
// TODO(future): add FeatureSFRPaging for C8051F120-family with banked SFR pages.

// Generic 8051 (default).
def : ProcessorModel<"generic", NoSchedModel, []>;

// Silicon Labs C8051F410 (25 MHz, 8 KB SRAM, 64 KB flash).
def : ProcessorModel<"c8051f410", NoSchedModel, [FeatureC8051]>;

include "MCS51RegisterInfo.td"
include "MCS51InstrInfo.td"
include "MCS51CallingConv.td"

def MCS51InstrInfo : InstrInfo;
def MCS51 : Target { let InstructionSet = MCS51InstrInfo; }
