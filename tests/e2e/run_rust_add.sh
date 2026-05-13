#!/usr/bin/env bash
# e2e simulator test: rust_add — Rust #[no_std] function compiled to MCS51.
#
# Pipeline:
#   rustc (preferred) or manual LLVM IR fallback -> llc -> sdas8051 -> sdcc -> ucsim
#
# Harness: hand-written 8051 assembly main() calls _rust_add(21, 21) so ACC should
# contain 42 at RET.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
COMMON_GIT_DIR="$(git -C "$REPO_ROOT" rev-parse --git-common-dir)"
COMMON_REPO_ROOT="$(cd "$COMMON_GIT_DIR/.." && pwd)"
DEFAULT_BUILD_DIR="${COMMON_REPO_ROOT}-build"
BUILD_DIR="${BUILD_DIR:-$DEFAULT_BUILD_DIR}"
if [ ! -x "$BUILD_DIR/bin/llc" ] && [ -x "$REPO_ROOT/build/bin/llc" ]; then
    BUILD_DIR="$REPO_ROOT/build"
fi
LLC="$BUILD_DIR/bin/llc"
TARGET_JSON="$REPO_ROOT/targets/mcs51-unknown-none-elf.json"
RUST_SRC="$REPO_ROOT/rust-demo/src/lib.rs"
MANUAL_LL="$REPO_ROOT/rust-demo/src/rust_add.manual.ll"
MODULE="rust_add"
WORK_DIR="$REPO_ROOT/build/e2e-rust-add"
S51_DEFAULT="/usr/bin/s51"

log() { echo "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

find_s51() {
    if command -v s51 >/dev/null 2>&1; then command -v s51
    elif [ -x "$S51_DEFAULT" ]; then echo "$S51_DEFAULT"
    elif command -v ucsim_51 >/dev/null 2>&1; then command -v ucsim_51
    else return 1; fi
}

require_tool() {
    if ! command -v "$1" >/dev/null 2>&1; then fail "required tool '$1' not found"; fi
}

prepare_workdir() {
    mkdir -p "$WORK_DIR"
    rm -f "$WORK_DIR"/${MODULE}.* \
        "$WORK_DIR"/rustc.log \
        "$WORK_DIR"/rustc-unstable.log \
        "$WORK_DIR"/llc.log \
        "$WORK_DIR"/as.log \
        "$WORK_DIR"/link.log \
        "$WORK_DIR"/sim.log \
        "$WORK_DIR"/disasm.log \
        "$WORK_DIR"/harness.s
}

write_harness() {
    cat >"$WORK_DIR/harness.s" <<'EOF'
.module rust_add_harness
.optsdcc -mmcs51 --model-small
.globl _main
.globl _rust_add
.area HOME    (CODE)
    ljmp _main
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
_main:
    mov r2, #0x15
    mov r3, #0x15
    lcall _rust_add
    ret
EOF
}

emit_rust_ir() {
    if [ ! -f "$TARGET_JSON" ]; then
        fail "missing target JSON: $TARGET_JSON"
    fi
    if [ ! -f "$RUST_SRC" ]; then
        fail "missing Rust source: $RUST_SRC"
    fi

    log "Attempting rustc -> LLVM IR using custom target JSON..."
    if rustc +nightly --edition 2021 \
        --target "$TARGET_JSON" \
        --emit=llvm-ir \
        -C panic=abort \
        -C opt-level=1 \
        --crate-type=lib \
        "$RUST_SRC" \
        -o "$WORK_DIR/${MODULE}.ll" >"$WORK_DIR/rustc.log" 2>&1; then
        echo "rustc frontend: custom target JSON accepted"
        return 0
    fi

    log "  rustc rejected the target; retrying with -Z unstable-options..."
    if rustc +nightly -Z unstable-options --edition 2021 \
        --target "$TARGET_JSON" \
        --emit=llvm-ir \
        -C panic=abort \
        -C opt-level=1 \
        --crate-type=lib \
        "$RUST_SRC" \
        -o "$WORK_DIR/${MODULE}.ll" >"$WORK_DIR/rustc-unstable.log" 2>&1; then
        echo "rustc frontend: accepted target JSON only with -Z unstable-options"
        return 0
    fi

    log "  rustc still rejected the target — falling back to manual LLVM IR."
    [ -f "$MANUAL_LL" ] || fail "missing manual LLVM IR fallback: $MANUAL_LL"
    cp "$MANUAL_LL" "$WORK_DIR/${MODULE}.ll"
    return 0
}

adapt_llc_asm() {
    {
        cat <<'HDR'
.module rust_add
.optsdcc -mmcs51 --model-small
.globl _rust_add
.area HOME    (CODE)
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
HDR
        sed -E 's/[[:space:]]*;.*$//; s/^rust_add:/_rust_add:/; /^\s*\./d; /^\s*$/d' "$WORK_DIR/${MODULE}.raw.s"
    } >"$WORK_DIR/${MODULE}.s"
}

build_with_llc() {
    [ -x "$LLC" ] || fail "custom llc not found: $LLC"
    require_tool sdas8051
    require_tool sdcc

    emit_rust_ir

    if ! "$LLC" -mtriple=mcs51-unknown-none-elf -filetype=asm \
        "$WORK_DIR/${MODULE}.ll" -o "$WORK_DIR/${MODULE}.raw.s" >"$WORK_DIR/llc.log" 2>&1; then
        cat "$WORK_DIR/llc.log" >&2 || true
        fail "llc failed for Rust IR"
    fi

    adapt_llc_asm
    write_harness

    if ! (cd "$WORK_DIR" && sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s >as.log 2>&1); then
        cat "$WORK_DIR/as.log" >&2 || true
        fail "sdas8051 failed for Rust output"
    fi

    if ! (cd "$WORK_DIR" && sdas8051 -plosgffw harness.rel harness.s >>as.log 2>&1); then
        cat "$WORK_DIR/as.log" >&2 || true
        fail "sdas8051 failed for harness"
    fi

    if ! (cd "$WORK_DIR" && sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel harness.rel >link.log 2>&1); then
        cat "$WORK_DIR/link.log" >&2 || true
        fail "sdcc link failed"
    fi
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
    stop_hex=$(printf '0x%04x' $((main_dec + 0x20)))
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
        echo "SKIP: s51 simulator not found" >&2
        exit 77
    fi

    prepare_workdir
    build_with_llc

    local main_hex
    main_hex=$(find_main_addr)
    [ -n "$main_hex" ] || fail "could not find _main in link map"

    local ret_hex
    ret_hex=$(find_ret_addr "$s51_bin" "$main_hex")
    [ -n "$ret_hex" ] || { cat "$WORK_DIR/disasm.log" >&2 || true; fail "could not find RET near _main"; }

    if ! run_in_simulator "$s51_bin" "$ret_hex"; then
        cat "$WORK_DIR/sim.log" >&2 || true
        fail "simulator run failed"
    fi

    local acc_hex
    acc_hex=$(grep -o 'ACC= 0x[0-9A-Fa-f]\+' "$WORK_DIR/sim.log" | head -1 | awk -F0x '{print $2}')
    [ -n "$acc_hex" ] || { cat "$WORK_DIR/sim.log" >&2 || true; fail "could not parse ACC from sim.log"; }

    local acc_dec
    acc_dec=$((16#$acc_hex))

    if [ -f "$WORK_DIR/rustc.log" ] && [ -s "$WORK_DIR/rustc.log" ]; then
        log "rustc.log: $WORK_DIR/rustc.log"
    fi
    if [ -f "$WORK_DIR/rustc-unstable.log" ] && [ -s "$WORK_DIR/rustc-unstable.log" ]; then
        log "rustc-unstable.log: $WORK_DIR/rustc-unstable.log"
    fi

    echo "Simulator ACC: 0x$acc_hex ($acc_dec)"
    if [ "$acc_dec" -eq 42 ]; then
        echo "PASS: rust_add(21, 21) returned 42"
        exit 0
    fi

    cat "$WORK_DIR/sim.log" >&2 || true
    fail "expected ACC=42, got ACC=$acc_dec"
}

main "$@"
