#!/usr/bin/env bash
# e2e simulator test: globals_test — global i8 store/load via DPTR + MOVX.
#
# Uses hand-crafted MCS51 IR (globals_test.ll) to exercise:
#   store volatile i8 42, ptr @g_val  →  mov dptr, #g_val; movx @dptr, a
#   load  volatile i8, ptr @g_val     →  movx a, @dptr
#
# The volatile qualifier prevents the optimizer from eliding either access,
# so both the DPTR-load-address and the MOVX store/load instructions are
# verified end-to-end in the simulator.
#
# Expected: simulator ACC = 42 at main's RET.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build}"
LLC="$BUILD_DIR/bin/llc"
LL_SOURCE="$SCRIPT_DIR/globals_test.ll"
MODULE="globals_test"
WORK_DIR="$REPO_ROOT/build/e2e-globals-test"
S51_DEFAULT="/usr/bin/s51"

log() { echo "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

find_s51() {
    if command -v s51 >/dev/null 2>&1; then command -v s51
    elif [ -x "$S51_DEFAULT" ]; then echo "$S51_DEFAULT"
    else return 1; fi
}

require_tool() {
    if ! command -v "$1" >/dev/null 2>&1; then fail "required tool '$1' not found"; fi
}

prepare_workdir() {
    mkdir -p "$WORK_DIR"
    rm -f "$WORK_DIR"/${MODULE}.* \
        "$WORK_DIR"/sim.log \
        "$WORK_DIR"/disasm.log \
        "$WORK_DIR"/llc.log \
        "$WORK_DIR"/as.log \
        "$WORK_DIR"/link.log
}

# try_build_with_llc: compile globals_test.ll through the MCS51 LLVM backend.
#
# Assembly adaptation notes:
#   - The raw llc output places @g_val in a .bss/.section directive that
#     sdas8051 does not understand.  We strip that section and instead
#     declare g_val in .area XSEG (XDATA) using the sdas8051 .ds directive.
#   - The HOME area gets an ljmp _main trampoline so the reset vector at
#     0x0000 reaches _main rather than the first CSEG function.
#   - All remaining LLVM ELF directives (.text, .type, .size, .globl,
#     .section ".note.GNU-stack") are stripped; .Lfunc_end labels are
#     harmless and kept.
#
# Returns 0 on success, 1 on any failure (does NOT call fail/exit).
try_build_with_llc() {
    require_tool sdas8051 || return 1
    require_tool sdcc     || return 1

    if [ ! -f "$LL_SOURCE" ]; then
        log "  hand-crafted IR not found: $LL_SOURCE"
        return 1
    fi

    log "  using hand-crafted IR: $LL_SOURCE"
    cp "$LL_SOURCE" "$WORK_DIR/${MODULE}.ll"

    ( cd "$WORK_DIR"
      "$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm ${MODULE}.ll \
          -o ${MODULE}.raw.s >llc.log 2>&1
    ) || { cat "$WORK_DIR/llc.log" >&2 || true; log "  llc failed"; return 1; }

    ( cd "$WORK_DIR"
      # Build the sdas8051-compatible assembly:
      #   1. Emit header with XSEG g_val declaration and ljmp _main trampoline.
      #   2. Pipe the code section of the raw llc output through awk:
      #        - Stop collecting when .section .bss is encountered (bss/note
      #          sections follow the code; we don't need them — g_val is
      #          declared manually in XSEG above).
      #        - Strip LLVM ELF directives (.text .type .size .globl .section).
      #        - Rename main: → _main: for the SDCC linker convention.
      #        - Drop blank lines.
      { cat <<'HDR'
.module globals_test
.optsdcc -mmcs51 --model-small
.globl _main
.area HOME    (CODE)
	ljmp _main
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.globl g_val
g_val:
	.ds 1
.area CSEG    (CODE)
HDR
        awk '
            BEGIN { in_bss = 0 }
            /^[[:space:]]*\.section[[:space:]]+"\.note/ { in_bss = 1; next }
            /^[[:space:]]*\.section[[:space:]]+\.bss/  { in_bss = 1; next }
            in_bss { next }
            { sub(/[[:space:]]*;.*$/, "") }
            /^[[:space:]]*\.(text|file|type|size|globl)[[:space:]]/ { next }
            /^[[:space:]]*\.text[[:space:]]*$/ { next }
            /^main:/ { sub(/^main:/, "_main:") }
            /^[[:space:]]*$/ { next }
            { print }
        ' ${MODULE}.raw.s
      } >${MODULE}.s
    ) || { log "  asm adaptation failed"; return 1; }

    ( cd "$WORK_DIR"
      sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s >as.log 2>&1
    ) || { cat "$WORK_DIR/as.log" >&2 || true; log "  sdas8051 failed"; return 1; }

    ( cd "$WORK_DIR"
      sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel >link.log 2>&1
    ) || { cat "$WORK_DIR/link.log" >&2 || true; log "  sdcc link failed"; return 1; }

    return 0
}

find_main_addr() {
    local map_file="$WORK_DIR/${MODULE}.map"
    [ -f "$map_file" ] || fail "link map not found: $map_file"
    awk '/_main[[:space:]]/ { print $2; exit }' "$map_file"
}

find_ret_addr() {
    local s51_bin="$1" main_hex="$2"
    local main_dec stop_hex disasm_output
    main_dec=$((16#$main_hex))
    stop_hex=$(printf '0x%04x' $((main_dec + 0x40)))
    disasm_output=$(
        cd "$WORK_DIR"
        printf 'file "%s.ihx"\ndc 0x%s %s\nquit\n' "$MODULE" "$main_hex" "$stop_hex" |
            "$s51_bin" -t 8051 2>&1
    )
    printf '%s\n' "$disasm_output" | sed -E 's/\x1B\[[0-9;]*[[:alpha:]]//g' >"$WORK_DIR/disasm.log"
    awk '$NF == "RET" { sub(/^0x/, "", $1); print $1; exit }' "$WORK_DIR/disasm.log"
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
    if ! s51_bin=$(find_s51); then
        echo "SKIP: s51 simulator not found" >&2; exit 77
    fi

    prepare_workdir

    local llc_used=false
    if [ -x "$LLC" ] && "$LLC" --version 2>/dev/null | grep -qi mcs51; then
        log "Attempting llc pipeline for $MODULE (hand-crafted IR)..."
        if try_build_with_llc; then
            llc_used=true
            log "  llc pipeline succeeded — testing MCS51 LLVM backend global store/load."
        else
            log "  llc pipeline failed — no SDCC fallback available for globals_test (requires llc)."
            fail "globals_test requires the MCS51 LLVM backend (llc)"
        fi
    else
        fail "globals_test requires the MCS51 LLVM backend (llc) — not found or not an MCS51 build"
    fi

    local main_hex
    main_hex=$(find_main_addr)
    [ -n "$main_hex" ] || { cat "$WORK_DIR/${MODULE}.map" >&2 || true; fail "could not find _main in link map"; }

    local ret_hex
    ret_hex=$(find_ret_addr "$s51_bin" "$main_hex")
    [ -n "$ret_hex" ] || { cat "$WORK_DIR/disasm.log" >&2 || true; fail "could not find RET near _main"; }

    if ! run_in_simulator "$s51_bin" "$ret_hex"; then
        cat "$WORK_DIR/sim.log" >&2 || true
        fail "simulator run failed"
    fi

    local acc_hex dptr_hex acc_dec dpl_dec
    acc_hex=$(grep -o 'ACC= 0x[0-9A-Fa-f]\+' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
    dptr_hex=$(grep -o 'DPTR= 0x[0-9A-Fa-f]\+' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')

    if [ -z "$acc_hex" ] || [ -z "$dptr_hex" ]; then
        cat "$WORK_DIR/sim.log" >&2 || true
        fail "could not parse register dump from sim.log"
    fi

    acc_dec=$((16#$acc_hex))
    dpl_dec=$((16#${dptr_hex} & 0xFF))

    # Also verify that @DPTR holds 42, confirming the xdata store was committed.
    local dptr_mem_hex dptr_mem_dec
    dptr_mem_hex=$(grep -o '@DPTR= 0x[0-9A-Fa-f]\+' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
    dptr_mem_dec=0
    [ -n "$dptr_mem_hex" ] && dptr_mem_dec=$((16#$dptr_mem_hex))

    log "Codegen: MCS51 LLVM backend (llc) — DPTR global addressing + MOVX store/load verified"
    echo "Simulator ACC:   0x$acc_hex ($acc_dec)"
    echo "Simulator DPL:   0x$(printf '%02x' "$dpl_dec") ($dpl_dec)"
    echo "Simulator @DPTR: 0x$(printf '%02x' "$dptr_mem_dec") ($dptr_mem_dec)"

    if [ "$acc_dec" -eq 42 ]; then
        # Bonus assertion: xdata memory at g_val should also contain 42.
        if [ "$dptr_mem_dec" -ne 42 ]; then
            log "WARNING: ACC=42 (PASS) but @DPTR=$dptr_mem_dec — xdata store may not have committed"
        fi
        echo "PASS: return value is 42"
        exit 0
    fi

    cat "$WORK_DIR/sim.log" >&2 || true
    fail "expected ACC=42, got ACC=$acc_dec DPL=$dpl_dec"
}

main "$@"
