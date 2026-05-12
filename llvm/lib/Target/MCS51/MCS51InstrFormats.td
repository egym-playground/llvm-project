//===-- MCS51InstrFormats.td - MCS51 Instruction Formats ----*- tablegen -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

class MCS51Inst<dag outs, dag ins, string asmstr, list<dag> pattern,
                InstrItinClass itin = NoItinerary>
    : Instruction {
  let Namespace = "MCS51";
  let OutOperandList = outs;
  let InOperandList = ins;
  let AsmString = asmstr;
  let Pattern = pattern;
  let Itinerary = itin;

  // MCS51 instructions are 1-3 bytes; encoding filled in by MC layer later.
  let Size = 0;
}

class MCS51Pseudo<dag outs, dag ins, string asmstr, list<dag> pattern,
                  InstrItinClass itin = NoItinerary>
    : MCS51Inst<outs, ins, asmstr, pattern, itin> {
  let isPseudo = 1;
  let isCodeGenOnly = 1;
}
