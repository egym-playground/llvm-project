// UNSUPPORTED: system-windows
// RUN: %clang -target mcs51-unknown-none-elf -mmcu=c8051f410 \
// RUN:        -### %s 2>&1 | FileCheck %s --check-prefix=CHECK-CC1

// CHECK-CC1: "-cc1"
// CHECK-CC1: "-triple" "mcs51-unknown-none-elf"
// CHECK-CC1: "-target-cpu" "c8051f410"

// Verify the linker step invokes sdcc with Intel Hex output.
// RUN: %clang -target mcs51-unknown-none-elf -mmcu=c8051f410 \
// RUN:        -### %s 2>&1 | FileCheck %s --check-prefix=CHECK-LD
// CHECK-LD: sdcc
// CHECK-LD: --out-fmt-ihx

// Verify -mmcu sets the __C8051F410__ macro.
// RUN: %clang -target mcs51-unknown-none-elf -mmcu=c8051f410 \
// RUN:        -dM -E - < /dev/null 2>&1 | FileCheck %s --check-prefix=CHECK-MCU
// CHECK-MCU: #define __C8051F410__ 1
// CHECK-MCU: #define __MCS51__ 1
