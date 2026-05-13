; Verify binary encodings for idata memory instructions.
; RUN: llc -mtriple=mcs51-unknown-none-elf -filetype=obj < %s -o %t
; RUN: od -A x -t x1z %t | FileCheck %s

 target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-f32:8-a:8-n8:16"
 target triple = "mcs51-unknown-none-elf"

 define i8 @load_indirect(i8* %ptr) {
   %val = load i8, i8* %ptr
   ret i8 %val
 }

 define void @store_indirect(i8* %ptr, i8 %val) {
   store i8 %val, i8* %ptr
   ret void
 }

 define i8 @load_direct() {
   %val = load i8, i8* inttoptr (i16 32 to i8*)
   ret i8 %val
 }

 define void @store_direct(i8 %val) {
   store i8 %val, i8* inttoptr (i16 32 to i8*)
   ret void
 }

 ; CHECK: e6 22 ea f6 22 e5 20 22 ea f5 20 22
