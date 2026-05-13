add_lit_testsuite(check-mcs51-codegen "MCS51 CodeGen tests"
  ${CMAKE_CURRENT_SOURCE_DIR}
  DEPENDS llc FileCheck
)
