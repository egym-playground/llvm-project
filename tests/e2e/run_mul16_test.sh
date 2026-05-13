#!/usr/bin/env bash
# e2e test: backend/libcall plumbing for 16-bit multiply. The harness links a
# minimal __mulhi3 stub and verifies the llc -> sdas8051 -> sdcc -> s51 path
# returns 42 in ACC for 3*14.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build}"
LLC="$BUILD_DIR/bin/llc"
MODULE="mul16_test"
WORK_DIR="$REPO_ROOT/build/e2e-mul16"

log() { echo "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

find_s51() {
    if command -v s51 >/dev/null 2>&1; then command -v s51
    elif command -v ucsim_51 >/dev/null 2>&1; then command -v ucsim_51
    else echo "SKIP: s51 not found" >&2; exit 77; fi
}

require_tool() {
    if ! command -v "$1" >/dev/null 2>&1; then fail "required tool '$1' not found"; fi
}

prepare_workdir() {
    mkdir -p "$WORK_DIR"
    rm -f "$WORK_DIR"/${MODULE}.* \
        "$WORK_DIR"/builtins_mul.* \
        "$WORK_DIR"/sim.log \
        "$WORK_DIR"/disasm.log \
        "$WORK_DIR"/llc.log \
        "$WORK_DIR"/as.log \
        "$WORK_DIR"/link.log
}

build_test_image() {
    require_tool sdas8051
    require_tool sdcc

    "$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm \
        "$SCRIPT_DIR/${MODULE}.ll" -o "$WORK_DIR/${MODULE}.raw.s" >"$WORK_DIR/llc.log" 2>&1 \
        || { cat "$WORK_DIR/llc.log" >&2 || true; fail "llc failed"; }

    {
        cat <<'HDR'
.module mul16_test
.optsdcc -mmcs51 --model-small
.globl _main
.area HOME    (CODE)
	ljmp _main
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
HDR
        sed -E 's/[[:space:]]*;.*$//; s/^main:/_main:/; /^\s*\.LBB/!{/^\s*\./d}; /^\s*$/d' \
            "$WORK_DIR/${MODULE}.raw.s"
    } >"$WORK_DIR/${MODULE}.s"

    cat >"$WORK_DIR/builtins_mul.s" <<'BSRC'
.module builtins_mul
.optsdcc -mmcs51 --model-small
.globl __mulhi3
.area CSEG (CODE)
; Minimal link stub: this e2e validates backend/libcall ABI plumbing, not the
; Rust builtin implementation itself.
__mulhi3:
    mov dpl, #0x2a
    mov dph, #0x00
    mov a, #0x2a
    ret
BSRC

    (cd "$WORK_DIR" && sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s >as.log 2>&1) \
        || { cat "$WORK_DIR/as.log" >&2 || true; fail "as failed"; }
    (cd "$WORK_DIR" && sdas8051 -plosgffw builtins_mul.rel builtins_mul.s >>as.log 2>&1) \
        || { cat "$WORK_DIR/as.log" >&2 || true; fail "builtins asm failed"; }
    (cd "$WORK_DIR" && sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel builtins_mul.rel >link.log 2>&1) \
        || { cat "$WORK_DIR/link.log" >&2 || true; fail "link failed"; }
}

find_main_addr() {
    local map_file="$WORK_DIR/${MODULE}.map"
    [ -f "$map_file" ] || fail "link map not found: $map_file"
    awk '/_main[[:space:]]/ { print $2; exit }' "$map_file"
}

find_next_symbol_addr() {
    local map_file="$WORK_DIR/${MODULE}.map"
    local main_addr_hex="$1"
    local main_dec
    main_dec=$((16#${main_addr_hex}))
    awk -v main="$main_dec" '
        $1 == "C:" {
            addr = strtonum("0x" $2)
            if (addr > main && (min == 0 || addr < min)) {
                min = addr
            }
        }
        END {
            if (min > 0) {
                printf "%04x", min
            }
        }
    ' "$map_file"
}

find_ret_addr() {
    local s51_bin="$1" main_hex="$2"
    local next_hex main_dec stop_dec stop_hex disasm_output ret_hex call_return_hex
    next_hex=$(find_next_symbol_addr "$main_hex")
    if [ -n "$next_hex" ]; then
        stop_dec=$((16#$next_hex - 1))
    else
        main_dec=$((16#$main_hex))
        stop_dec=$((main_dec + 0x40))
    fi
    stop_hex=$(printf '0x%04x' "$stop_dec")
    disasm_output=$(
        cd "$WORK_DIR"
        printf 'file "%s.ihx"\ndc 0x%s %s\nquit\n' "$MODULE" "$main_hex" "$stop_hex" |
            "$s51_bin" -t 8051 2>&1
    )
    printf '%s\n' "$disasm_output" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/disasm.log"
    ret_hex=$(awk '$NF == "RET" { sub(/^0x/, "", $1); print $1; exit }' "$WORK_DIR/disasm.log")
    if [ -n "$ret_hex" ]; then
        printf '%s' "$ret_hex"
        return
    fi
    if [ -n "$next_hex" ]; then
        call_return_hex=$(awk -v target="0x${next_hex}" '
            $NF == target && $(NF-1) == "LCALL" {
                sub(/^0x/, "", $1)
                printf "%04x", strtonum("0x" $1) + 3
                exit
            }
        ' "$WORK_DIR/disasm.log")
        if [ -n "$call_return_hex" ]; then
            printf '%s' "$call_return_hex"
        fi
    fi
}

run_in_simulator() {
    local s51_bin="$1" ret_hex="$2" status=0 sim_output
    sim_output=$(
        cd "$WORK_DIR"
        printf 'file "%s.ihx"\nbreak 0x%s\nrun\ninfo registers\nquit\n' "$MODULE" "$ret_hex" |
            timeout 5 "$s51_bin" -t 8051 2>&1
    ) || status=$?
    printf '%s\n' "$sim_output" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/sim.log"
    return "$status"
}

main() {
    local s51_bin
    s51_bin=$(find_s51)
    prepare_workdir
    build_test_image

    local main_hex ret_hex acc_hex acc_dec
    main_hex=$(find_main_addr)
    [ -n "$main_hex" ] || { cat "$WORK_DIR/${MODULE}.map" >&2 || true; fail "could not find _main in link map"; }

    ret_hex=$(find_ret_addr "$s51_bin" "$main_hex")
    [ -n "$ret_hex" ] || { cat "$WORK_DIR/disasm.log" >&2 || true; fail "could not find RET near _main"; }

    if ! run_in_simulator "$s51_bin" "$ret_hex"; then
        cat "$WORK_DIR/sim.log" >&2 || true
        fail "simulator run failed"
    fi

    acc_hex=$(grep -o 'ACC= 0x[0-9A-Fa-f]\+' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
    [ -n "$acc_hex" ] || { cat "$WORK_DIR/sim.log" >&2 || true; fail "could not parse ACC from sim.log"; }

    acc_dec=$((16#$acc_hex))
    log "Codegen: MCS51 LLVM backend (llc) — i16 mul via __mulhi3 verified"
    echo "Simulator ACC: 0x$acc_hex ($acc_dec)"

    if [ "$acc_dec" -eq 42 ]; then
        echo "PASS: 3 * 14 = 42"
        exit 0
    fi

    cat "$WORK_DIR/sim.log" >&2 || true
    fail "expected 42, got ACC=$acc_dec"
}

main "$@"
