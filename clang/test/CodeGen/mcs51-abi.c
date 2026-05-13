// RUN: %clang_cc1 -triple mcs51-unknown-none-elf -emit-llvm -o - %s | FileCheck %s

// i8 return: must NOT be extended to i16.
// CHECK-LABEL: define{{.*}} i8 @ret_i8()
// CHECK: ret i8
char ret_i8(void) { return 42; }

// i16 return: direct.
// CHECK-LABEL: define{{.*}} i16 @ret_i16()
// CHECK: ret i16
int ret_i16(void) { return 42; }

// Six i8 args fit in R2-R7  direct.
// CHECK-LABEL: define{{.*}} i8 @six_args(i8{{.*}}, i8{{.*}}, i8{{.*}}, i8{{.*}}, i8{{.*}}, i8{{.*}})
char six_args(char a, char b, char c, char d, char e, char f) {
    return a + b + c + d + e + f;
}

// i16 arg direct.
// CHECK-LABEL: define{{.*}} i16 @takes_int(i16{{.*}})
int takes_int(int x) { return x + 1; }

// Small struct (≤ 2 bytes) returned directly.
// CHECK-LABEL: define{{.*}} i16 @ret_small_struct()
// CHECK-NOT: sret
struct Small { char x; char y; };
struct Small ret_small_struct(void) {
    struct Small s = {1, 2};
    return s;
}

// Large struct (> 2 bytes) returned via sret pointer.
// CHECK-LABEL: define{{.*}} void @ret_large_struct(ptr{{.*}} sret
struct Large { char x[4]; };
struct Large ret_large_struct(void) {
    struct Large s = {{1, 2, 3, 4}};
    return s;
}

// MCS51 char is unsigned by default (SDCC convention).
// Verified via: clang -target mcs51-unknown-none-elf -dM -E - < /dev/null | grep CHAR_UNSIGNED
