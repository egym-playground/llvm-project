include_directories(${CMAKE_CURRENT_BINARY_DIR}/..
                    ${CMAKE_CURRENT_SOURCE_DIR}/..)

add_llvm_component_library(LLVMMCS51Desc
  MCS51AsmBackend.cpp
  MCS51InstPrinter.cpp
  MCS51MCAsmInfo.cpp
  MCS51MCCodeEmitter.cpp
  MCS51MCTargetDesc.cpp

  LINK_COMPONENTS
  MC
  MCS51Info
  Support
  TargetParser

  ADD_TO_COMPONENT
  MCS51
)

add_dependencies(LLVMMCS51Desc MCS51CommonTableGen)
