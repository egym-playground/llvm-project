# End-to-end tests

## ret42

Compiles `ret42.c` (returns 42) and runs in the s51 8051 simulator.

**Before T9** (MCS51 llc not built): uses SDCC fallback.
**After T9**: uses the custom llc → sdas8051 → sdcc link pipeline.

Run:
    bash tests/e2e/run_ret42.sh

## uart_test

Compiles `uart_test.ll`, writes `'*'` (ASCII 42) to SBUF direct address `0x99`,
runs the image in uCSim, and verifies the captured UART byte.

Run:
    BUILD_DIR=<path-to-build-dir> bash tests/e2e/run_uart_test.sh
