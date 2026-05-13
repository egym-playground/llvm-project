; MCS51 UART output test.
; Writes ASCII '*' (42) to SBUF at direct address 0x99, then spins so uCSim has
; time to flush the byte into its serial-output file before timeout stops the run.

target triple = "mcs51-unknown-none-elf"
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"

define void @main() {
entry:
  %sbuf = inttoptr i16 153 to ptr
  store i8 42, ptr %sbuf, align 1
  br label %halt

halt:
  br label %halt
}
