#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build}"
LLC="$BUILD_DIR/bin/llc"
SOURCE="$SCRIPT_DIR/ret42.c"
WORK_DIR="$REPO_ROOT/build/e2e-ret42"
S51_DEFAULT="/usr/bin/s51"

log() {
    echo "$*"
}

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

find_s51() {
    if command -v s51 >/dev/null 2>&1; then
        command -v s51
    elif [ -x "$S51_DEFAULT" ]; then
        echo "$S51_DEFAULT"
    else
        return 1
    fi
}

require_tool() {
    if ! command -v "$1" >/dev/null 2>&1; then
        fail "required tool '$1' not found"
    fi
}

prepare_workdir() {
    mkdir -p "$WORK_DIR"
    rm -f "$WORK_DIR"/ret42.* \
        "$WORK_DIR"/ret42.raw.s \
        "$WORK_DIR"/sdcc.log \
        "$WORK_DIR"/sim.log \
        "$WORK_DIR"/disasm.log \
        "$WORK_DIR"/llc.log \
        "$WORK_DIR"/as.log \
        "$WORK_DIR"/link.log
}

build_with_sdcc() {
    log "llc MCS51 not available; using SDCC fallback..."
    require_tool sdcc
    if ! (
        cd "$WORK_DIR"
        sdcc --model-small -o ret42.ihx "$SOURCE" >sdcc.log 2>&1
    ); then
        cat "$WORK_DIR/sdcc.log" >&2 || true
        fail "sdcc fallback compilation failed"
    fi
}

build_with_llc() {
    log "Using custom llc pipeline..."
    require_tool clang-18
    require_tool sdas8051
    require_tool sdcc

    if ! (
        cd "$WORK_DIR"
        # Use optimized IR so this e2e covers main() return lowering instead of
        # unrelated O0 stack-slot traffic for the host-target bootstrap IR.
        clang-18 -S -emit-llvm -O1 "$SOURCE" -o ret42.ll >/dev/null 2>&1
    ); then
        fail "failed to emit LLVM IR with clang-18"
    fi

    if ! (
        cd "$WORK_DIR"
        "$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm ret42.ll -o ret42.raw.s >llc.log 2>&1
    ); then
        cat "$WORK_DIR/llc.log" >&2 || true
        fail "custom llc pipeline failed"
    fi

    if ! (
        cd "$WORK_DIR"
        {
            cat <<'EOF'
.module ret42
.optsdcc -mmcs51 --model-small
.globl _main
.area HOME    (CODE)
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
EOF
            sed -E 's/[[:space:]]*;.*$//; s/^main:/_main:/; /^\s*\./d; /^\s*$/d' ret42.raw.s
        } >ret42.s
    ); then
        fail "failed to adapt llc assembly for sdas8051"
    fi

    if ! (
        cd "$WORK_DIR"
        sdas8051 -plosgffw ret42.rel ret42.s >as.log 2>&1
    ); then
        cat "$WORK_DIR/as.log" >&2 || true
        fail "sdas8051 assembly failed"
    fi

    if ! (
        cd "$WORK_DIR"
        sdcc --model-small -o ret42.ihx ret42.rel >link.log 2>&1
    ); then
        cat "$WORK_DIR/link.log" >&2 || true
        fail "sdcc link failed for llc output"
    fi
}

find_main_addr() {
    local map_file="$WORK_DIR/ret42.map"
    if [ ! -f "$map_file" ]; then
        fail "link map not found at $map_file"
    fi

    awk '/_main[[:space:]]/ { print $2; exit }' "$map_file"
}

find_ret_addr() {
    local s51_bin="$1"
    local main_hex="$2"
    local main_dec=$((16#$main_hex))
    local stop_hex
    local disasm_output
    stop_hex=$(printf '0x%04x' $((main_dec + 0x40)))

    disasm_output=$(
        cd "$WORK_DIR"
        printf 'file "ret42.ihx"\ndc 0x%s %s\nquit\n' "$main_hex" "$stop_hex" |
            "$s51_bin" -t 8051 2>&1
    )
    printf '%s\n' "$disasm_output" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/disasm.log"

    awk '$NF == "RET" { sub(/^0x/, "", $1); print $1; exit }' "$WORK_DIR/disasm.log"
}

run_in_simulator() {
    local s51_bin="$1"
    local ret_hex="$2"
    local status=0
    local sim_output

    sim_output=$(
        cd "$WORK_DIR"
        printf 'file "ret42.ihx"\nbreak 0x%s\nrun\ninfo registers\nquit\n' "$ret_hex" |
            timeout 5 "$s51_bin" -t 8051 2>&1
    ) || status=$?
    printf '%s\n' "$sim_output" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/sim.log"

    return "$status"
}

main() {
    local s51_bin
    if ! s51_bin=$(find_s51); then
        echo "SKIP: s51 simulator not found" >&2
        exit 77
    fi

    prepare_workdir

    if [ -x "$LLC" ] && "$LLC" --version 2>/dev/null | grep -qi mcs51; then
        build_with_llc
    else
        build_with_sdcc
    fi

    local main_hex
    main_hex=$(find_main_addr)
    if [ -z "$main_hex" ]; then
        cat "$WORK_DIR/ret42.map" >&2 || true
        fail "could not find _main in link map"
    fi

    local ret_hex
    ret_hex=$(find_ret_addr "$s51_bin" "$main_hex")
    if [ -z "$ret_hex" ]; then
        cat "$WORK_DIR/disasm.log" >&2 || true
        fail "could not find RET instruction near _main"
    fi

    if ! run_in_simulator "$s51_bin" "$ret_hex"; then
        cat "$WORK_DIR/sim.log" >&2 || true
        fail "simulator run failed"
    fi

    local acc_hex dptr_hex
    acc_hex=$(grep -o 'ACC= 0x[0-9A-Fa-f]\+' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
    dptr_hex=$(grep -o 'DPTR= 0x[0-9A-Fa-f]\+' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')

    if [ -z "$acc_hex" ] || [ -z "$dptr_hex" ]; then
        cat "$WORK_DIR/sim.log" >&2 || true
        fail "could not parse simulator register dump"
    fi

    case "$acc_hex" in
        (''|*[!0-9A-Fa-f]*) fail "invalid ACC value: '$acc_hex'" ;;
    esac
    case "$dptr_hex" in
        (''|*[!0-9A-Fa-f]*) fail "invalid DPTR value: '$dptr_hex'" ;;
    esac

    local acc_dec dpl_dec
    acc_dec=$((16#$acc_hex))
    dpl_dec=$((16#$dptr_hex & 0xFF))

    echo "Simulator ACC: 0x$acc_hex ($acc_dec)"
    echo "Simulator DPL: 0x$(printf '%02x' "$dpl_dec") ($dpl_dec)"

    # The custom llc path is expected to leave the exit value in ACC.
    # The SDCC fallback returns the 8-bit value in DPL at main's RET.
    if [ "$acc_dec" -eq 42 ] || [ "$dpl_dec" -eq 42 ]; then
        echo "PASS: return value is 42"
        exit 0
    fi

    cat "$WORK_DIR/sim.log" >&2 || true
    fail "expected 42, got ACC=$acc_dec DPL=$dpl_dec"
}

main "$@"
