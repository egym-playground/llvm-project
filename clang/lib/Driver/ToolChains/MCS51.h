//===--- MCS51.h - MCS-51 ToolChain Implementations ------------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
///
/// \file
/// Declares the MCS-51 (8051) driver toolchain and assembler/linker tools.
///
//===----------------------------------------------------------------------===//

#ifndef LLVM_CLANG_LIB_DRIVER_TOOLCHAINS_MCS51_H
#define LLVM_CLANG_LIB_DRIVER_TOOLCHAINS_MCS51_H

#include "Gnu.h"
#include "clang/Driver/InputInfo.h"
#include "clang/Driver/Tool.h"
#include "clang/Driver/ToolChain.h"

namespace clang {
namespace driver {
namespace toolchains {

/// MCS-51 toolchain: wraps SDCC (sdas8051 + sdld) as assembler and linker.
class LLVM_LIBRARY_VISIBILITY MCS51ToolChain : public Generic_ELF {
public:
  MCS51ToolChain(const Driver &D, const llvm::Triple &Triple,
                 const llvm::opt::ArgList &Args);

  void AddClangSystemIncludeArgs(
      const llvm::opt::ArgList &DriverArgs,
      llvm::opt::ArgStringList &CC1Args) const override;

  void addClangTargetOptions(
      const llvm::opt::ArgList &DriverArgs,
      llvm::opt::ArgStringList &CC1Args,
      Action::OffloadKind DeviceOffloadKind) const override;

  bool HasNativeLLVMSupport() const override { return true; }
  bool useIntegratedAs() const override { return false; }

  /// Returns the SDCC installation root (e.g. /usr/share/sdcc), or empty.
  std::string findSDCCInstallation() const;

protected:
  Tool *buildAssembler() const override;
  Tool *buildLinker() const override;

private:
  std::string SDCCRoot; ///< Cached SDCC root path.
};

} // end namespace toolchains

namespace tools {
namespace MCS51 {

/// Invokes sdas8051 to assemble MCS-51 assembly to a relocatable object.
class LLVM_LIBRARY_VISIBILITY Assembler final : public Tool {
public:
  Assembler(const ToolChain &TC)
      : Tool("MCS51::Assembler", "sdas8051", TC) {}

  bool hasIntegratedCPP() const override { return false; }

  void ConstructJob(Compilation &C, const JobAction &JA,
                    const InputInfo &Output, const InputInfoList &Inputs,
                    const llvm::opt::ArgList &TCArgs,
                    const char *LinkingOutput) const override;
};

/// Invokes sdld to link relocatable objects into an Intel Hex file.
class LLVM_LIBRARY_VISIBILITY Linker final : public Tool {
public:
  Linker(const ToolChain &TC) : Tool("MCS51::Linker", "sdld", TC) {}

  bool hasIntegratedCPP() const override { return false; }
  bool isLinkJob() const override { return true; }

  void ConstructJob(Compilation &C, const JobAction &JA,
                    const InputInfo &Output, const InputInfoList &Inputs,
                    const llvm::opt::ArgList &TCArgs,
                    const char *LinkingOutput) const override;
};

} // end namespace MCS51
} // end namespace tools
} // end namespace driver
} // end namespace clang

#endif // LLVM_CLANG_LIB_DRIVER_TOOLCHAINS_MCS51_H
