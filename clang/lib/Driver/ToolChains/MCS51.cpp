//===--- MCS51.cpp - MCS-51 ToolChain Implementations -------------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// MCS-51 (8051) driver toolchain: discovers SDCC and wires
/// sdas8051 (assembler) + sdld (linker) for the C -> .ihx pipeline.
///
//===----------------------------------------------------------------------===//

#include "MCS51.h"
#include "CommonArgs.h"
#include "clang/Driver/Compilation.h"
#include "clang/Driver/DriverDiagnostic.h"
#include "clang/Driver/InputInfo.h"
#include "clang/Driver/Options.h"
#include "llvm/Option/ArgList.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/Path.h"
#include "llvm/Support/Process.h"

using namespace clang::driver;
using namespace clang::driver::toolchains;
using namespace clang::driver::tools;
using namespace clang;
using namespace llvm::opt;

// ---------------------------------------------------------------------------
// MCS51ToolChain
// ---------------------------------------------------------------------------

std::string MCS51ToolChain::findSDCCInstallation() const {
  // 1. $SDCC_HOME environment variable.
  if (auto Env = llvm::sys::Process::GetEnv("SDCC_HOME"))
    if (llvm::sys::fs::is_directory(*Env))
      return *Env;

  // 2. Parent directory of `sdcc` on PATH.
  if (auto SDCCPath = llvm::sys::findProgramByName("sdcc")) {
    llvm::SmallString<256> Parent(*SDCCPath);
    llvm::sys::path::remove_filename(Parent); // strip /bin/sdcc -> /bin
    llvm::sys::path::remove_filename(Parent); // strip /bin -> root
    if (llvm::sys::fs::is_directory(Parent))
      return std::string(Parent);
  }

  // 3. Well-known installation paths.
  static const StringRef CommonPaths[] = {
      "/usr/local/share/sdcc",
      "/usr/share/sdcc",
  };
  for (StringRef P : CommonPaths)
    if (llvm::sys::fs::is_directory(P))
      return std::string(P);

  return "";
}

MCS51ToolChain::MCS51ToolChain(const Driver &D, const llvm::Triple &Triple,
                                const ArgList &Args)
    : Generic_ELF(D, Triple, Args) {
  SDCCRoot = findSDCCInstallation();

  if (SDCCRoot.empty() && !Args.hasArg(options::OPT_nostdlib) &&
      !Args.hasArg(options::OPT_nodefaultlibs))
    D.Diag(diag::warn_drv_mcs51_sdcc_not_found);
}

void MCS51ToolChain::AddClangSystemIncludeArgs(const ArgList &DriverArgs,
                                               ArgStringList &CC1Args) const {
  if (DriverArgs.hasArg(options::OPT_nostdinc) ||
      DriverArgs.hasArg(options::OPT_nostdlibinc) || SDCCRoot.empty())
    return;

  // Add $(SDCC_HOME)/include/mcs51 and $(SDCC_HOME)/include.
  for (StringRef Sub : {"include/mcs51", "include"}) {
    llvm::SmallString<256> Dir(SDCCRoot);
    llvm::sys::path::append(Dir, Sub);
    if (llvm::sys::fs::is_directory(Dir))
      addSystemInclude(DriverArgs, CC1Args, Dir);
  }
}

void MCS51ToolChain::addClangTargetOptions(
    const ArgList &DriverArgs, ArgStringList &CC1Args,
    Action::OffloadKind) const {
  // MCS51 does not use .init_array or __cxa_atexit (no runtime support).
  if (!DriverArgs.hasFlag(options::OPT_fuse_init_array,
                          options::OPT_fno_use_init_array, false))
    CC1Args.push_back("-fno-use-init-array");
  if (!DriverArgs.hasFlag(options::OPT_fuse_cxa_atexit,
                          options::OPT_fno_use_cxa_atexit, false))
    CC1Args.push_back("-fno-use-cxa-atexit");

  // Handle -mmcu= option: pass it as -target-cpu to CC1.
  if (Arg *A = DriverArgs.getLastArg(options::OPT_mmcu_EQ)) {
    StringRef MCU = A->getValue();
    CC1Args.push_back("-target-cpu");
    CC1Args.push_back(DriverArgs.MakeArgString(MCU));
    A->claim();
  }
}

Tool *MCS51ToolChain::buildAssembler() const {
  return new tools::MCS51::Assembler(*this);
}

Tool *MCS51ToolChain::buildLinker() const {
  return new tools::MCS51::Linker(*this);
}

// ---------------------------------------------------------------------------
// tools::MCS51::Assembler
// ---------------------------------------------------------------------------

void tools::MCS51::Assembler::ConstructJob(Compilation &C,
                                           const JobAction &JA,
                                           const InputInfo &Output,
                                           const InputInfoList &Inputs,
                                           const ArgList &Args,
                                           const char *LinkingOutput) const {
  assert(Inputs.size() == 1 && "MCS51 assembler expects exactly one input");

  const std::string InFile = Inputs[0].getFilename();
  const std::string OutFile = Output.getFilename();
  const std::string SDASPath = getToolChain().GetProgramPath("sdas8051");

  // LLVM emits GNU-style assembly; sdas8051 requires SDCC format.
  // Preprocessing: strip GNU directives, prefix main: -> _main:, add SDCC header.
  // Use a temp file since sdas8051 doesn't support stdin.
  const std::string Pipeline =
      "TMPASM=\".mcs51_asm_$$.asm\"; "
      "trap 'rm -f \"$TMPASM\"' EXIT; "
      "{ printf '.module mcs51\\n"
      ".optsdcc -mmcs51 --model-small\\n"
      ".globl _main\\n"
      ".area HOME (CODE)\\n"
      ".area PSEG (PAG,XDATA)\\n"
      ".area XSEG (XDATA)\\n"
      ".area CSEG (CODE)\\n'; "
      "sed -E 's/[[:space:]]*;.*$//; s/^main:$/_main:/; /^[[:space:]]*\\./d; /^[[:space:]]*$/d' "
      + InFile +
      "; } > \"$TMPASM\" && " + SDASPath + " -plo " + OutFile + " \"$TMPASM\"";

  const char *Exec = Args.MakeArgString("/bin/sh");
  ArgStringList CmdArgs;
  CmdArgs.push_back("-c");
  CmdArgs.push_back(Args.MakeArgString(Pipeline));
  C.addCommand(std::make_unique<Command>(JA, *this,
                                         ResponseFileSupport::None(),
                                         Exec, CmdArgs, Inputs, Output));
}

// ---------------------------------------------------------------------------
// tools::MCS51::Linker
// ---------------------------------------------------------------------------

void tools::MCS51::Linker::ConstructJob(Compilation &C, const JobAction &JA,
                                        const InputInfo &Output,
                                        const InputInfoList &Inputs,
                                        const ArgList &Args,
                                        const char *LinkingOutput) const {
  // sdcc requires .rel extension for object inputs; Clang's driver assigns .o.
  // Rename .o → .rel via shell before invoking sdcc, and request Intel Hex
  // output (--out-fmt-ihx).
  std::string InputList;
  for (const InputInfo &II : Inputs) {
    InputList += " '";
    InputList += II.getFilename();
    InputList += "'";
  }

  const std::string OutFile = Output.getFilename();
  const std::string SDCCPath = getToolChain().GetProgramPath("sdcc");

  const std::string Pipeline =
      "RELFILES=''; "
      "for F in" + InputList + "; do "
      "  R=\"${F%.o}.rel\"; cp \"$F\" \"$R\"; RELFILES=\"$RELFILES $R\"; "
      "done; "
      + SDCCPath + " --model-small --out-fmt-ihx -o '" + OutFile + "' $RELFILES";

  const char *Exec = Args.MakeArgString("/bin/sh");
  ArgStringList CmdArgs;
  CmdArgs.push_back("-c");
  CmdArgs.push_back(Args.MakeArgString(Pipeline));
  C.addCommand(std::make_unique<Command>(JA, *this,
                                         ResponseFileSupport::None(),
                                         Exec, CmdArgs, Inputs, Output));
}
