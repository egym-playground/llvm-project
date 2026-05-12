; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=asm < %s | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

define i8 @local_leaf(i8 %x) {
entry:
  ret i8 %x
}

; CHECK-LABEL: call_local:
; CHECK:       lcall local_leaf
define i8 @call_local(i8 %x) {
entry:
  %result = call i8 @local_leaf(i8 %x)
  ret i8 %result
}
