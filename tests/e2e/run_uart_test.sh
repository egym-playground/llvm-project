#!/usr/bin/env bash
# e2e test: direct-address UART output through SBUF (0x99). The harness drives
# llc -> sdas8051 -> sdcc -> s51 and verifies uCSim serial output contains '*'.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build}"
LLC="$BUILD_DIR/bin/llc"
MODULE="uart_test"
WORK_DIR="$REPO_ROOT/build/e2e-uart"
SERIAL_OUT="$WORK_DIR/uart.out"

log() { echo "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

find_s51() {
    if command -v s51 >/dev/null 2>&1; then
        command -v s51
    elif command -v ucsim_51 >/dev/null 2>&1; then
        command -v ucsim_51
    else
        echo "SKIP: s51 not found" >&2
        exit 77
    fi
}

require_tool() {
    if ! command -v "$1" >/dev/null 2>&1; then
        fail "required tool '$1' not found"
    fi
}

prepare_workdir() {
    mkdir -p "$WORK_DIR"
    rm -f "$WORK_DIR"/${MODULE}.* \
        "$WORK_DIR"/llc.log \
        "$WORK_DIR"/as.log \
        "$WORK_DIR"/link.log \
        "$WORK_DIR"/sim.log \
        "$SERIAL_OUT"
}

build_test_image() {
    require_tool sdas8051
    require_tool sdcc

    "$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm \
        "$SCRIPT_DIR/${MODULE}.ll" -o "$WORK_DIR/${MODULE}.raw.s" >"$WORK_DIR/llc.log" 2>&1 \
        || { cat "$WORK_DIR/llc.log" >&2 || true; fail "llc failed"; }

    {
        cat <<'HDR'
.module uart_test
.optsdcc -mmcs51 --model-small
.globl _main
.area HOME    (CODE)
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
HDR
        sed -E '/^\s*\.(file|text|globl|type|size|ident|section|note)/d; s/[[:space:]]*;.*$//; s/^main:/_main:/; /^\s*$/d' \
            "$WORK_DIR/${MODULE}.raw.s"
    } >"$WORK_DIR/${MODULE}.s"

    (cd "$WORK_DIR" && sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s >as.log 2>&1) \
        || { cat "$WORK_DIR/as.log" >&2 || true; fail "as failed"; }
    (cd "$WORK_DIR" && sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel >link.log 2>&1) \
        || { cat "$WORK_DIR/link.log" >&2 || true; fail "link failed"; }
}

run_in_simulator() {
    local s51_bin="$1"
    local status=0
    local attempt

    printf 'file "%s"\nrun\n' "$WORK_DIR/${MODULE}.ihx" |
        timeout 1 "$s51_bin" -t 8051 -S out="$SERIAL_OUT" \
        >"$WORK_DIR/sim.log" 2>&1 || status=$?

    case "$status" in
        0|124) ;;
        *) cat "$WORK_DIR/sim.log" >&2 || true; fail "simulator run failed" ;;
    esac

    for attempt in 1 2 3 4 5; do
        if [ -s "$SERIAL_OUT" ]; then
            return 0
        fi
        sleep 0.1
    done

    return 0
}

main() {
    local s51_bin first_hex first_dec
    s51_bin=$(find_s51)
    prepare_workdir
    build_test_image
    run_in_simulator "$s51_bin"

    [ -s "$SERIAL_OUT" ] || { cat "$WORK_DIR/sim.log" >&2 || true; fail "UART output file is empty"; }

    first_hex=$(od -An -t x1 -N 1 "$SERIAL_OUT" | tr -d '[:space:]')
    [ -n "$first_hex" ] || fail "could not parse UART output byte"

    first_dec=$((16#$first_hex))
    log "Codegen: MCS51 LLVM backend (llc) — direct SBUF store verified"
    echo "UART byte: 0x$first_hex ($first_dec)"

    if [ "$first_dec" -eq 42 ]; then
        echo "PASS: UART emitted '*'"
        exit 0
    fi

    fail "expected UART byte 42 ('*'), got $first_dec"
}

main "$@"
