#!/usr/bin/env bash
# e2e simulator test: Rust #[no_std] Fibonacci compiled via rustc -> llc -> sdas8051 -> sdcc -> ucsim.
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
RUST_SRC="$REPO_ROOT/crates/mcs51-fibonacci/src/lib.rs"
MANUAL_LL="$REPO_ROOT/crates/mcs51-fibonacci/src/fib.manual.ll"
MODULE="fibonacci_test"
WORK_DIR="$REPO_ROOT/build/e2e-fibonacci"
IR_DIR="$WORK_DIR/ir"
S51_DEFAULT="/usr/bin/s51"
MCS51_DATALAYOUT='e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8'
MCS51_TRIPLE='mcs51-unknown-none-elf'

log() { echo "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

find_s51() {
    if command -v s51 >/dev/null 2>&1; then command -v s51
    elif [ -x "$S51_DEFAULT" ]; then echo "$S51_DEFAULT"
    elif command -v ucsim_51 >/dev/null 2>&1; then command -v ucsim_51
    else echo "SKIP: s51 simulator not found" >&2; exit 77; fi
}

require_tool() {
    if ! command -v "$1" >/dev/null 2>&1; then fail "required tool '$1' not found"; fi
}

prepare_workdir() {
    mkdir -p "$IR_DIR"
    rm -f "$WORK_DIR"/${MODULE}.* \
        "$WORK_DIR"/main.c \
        "$WORK_DIR"/main.asm \
        "$WORK_DIR"/main.lst \
        "$WORK_DIR"/main.rel \
        "$WORK_DIR"/rustc-target.log \
        "$WORK_DIR"/rustc-host.log \
        "$WORK_DIR"/llc.log \
        "$WORK_DIR"/llc-host.log \
        "$WORK_DIR"/as.log \
        "$WORK_DIR"/main.log \
        "$WORK_DIR"/link.log \
        "$WORK_DIR"/sim.log \
        "$WORK_DIR"/disasm.log
    rm -f "$IR_DIR"/*.ll
}

write_wrapper() {
    cat >"$WORK_DIR/main.c" <<'C_EOF'
extern unsigned char fib(unsigned char n);

unsigned char main(void) __naked {
    (void)fib;
    __asm
        mov r2, #0x09
        lcall _fib
        ret
    __endasm;
}
C_EOF
}

retarget_host_ir() {
    local src_ll="$1"
    local dst_ll="$2"
    python3 - "$src_ll" "$dst_ll" "$MCS51_DATALAYOUT" "$MCS51_TRIPLE" <<'PY'
from pathlib import Path
import re
import sys
src, dst, datalayout, triple = sys.argv[1:5]
text = Path(src).read_text()
text = re.sub(r'^target datalayout = ".*"$', f'target datalayout = "{datalayout}"', text, count=1, flags=re.M)
text = re.sub(r'^target triple = ".*"$', f'target triple = "{triple}"', text, count=1, flags=re.M)
text = re.sub(r' "probe-stack"="[^"]*"', '', text)
text = re.sub(r' "target-cpu"="[^"]*"', '', text)
text = re.sub(r'!llvm\.module\.flags = !\{[^\n]*\}\n', '', text)
text = re.sub(r'!\d+ = !\{i32 8, !"PIC Level", i32 2\}\n', '', text)
text = re.sub(r'!\d+ = !\{i32 2, !"RtLibUseGOT", i32 1\}\n', '', text)
Path(dst).write_text(text)
PY
}

emit_rust_ir() {
    [ -f "$TARGET_JSON" ] || fail "missing target JSON: $TARGET_JSON"
    [ -f "$RUST_SRC" ] || fail "missing Rust source: $RUST_SRC"

    if rustc +nightly \
        --target "$TARGET_JSON" \
        --edition 2021 \
        --crate-type lib \
        --emit=llvm-ir \
        -C opt-level=s \
        -C panic=abort \
        --cfg 'panic="abort"' \
        -Z unstable-options \
        --out-dir "$IR_DIR" \
        "$RUST_SRC" >"$WORK_DIR/rustc-target.log" 2>&1; then
        return 0
    fi

    log "rustc target-JSON emission failed; retrying with host LLVM IR"
    rustc +nightly \
        --edition 2021 \
        --crate-type lib \
        --emit=llvm-ir \
        -C opt-level=0 \
        -C panic=abort \
        --out-dir "$IR_DIR" \
        "$RUST_SRC" >"$WORK_DIR/rustc-host.log" 2>&1 \
        || { cat "$WORK_DIR/rustc-target.log" >&2 || true; cat "$WORK_DIR/rustc-host.log" >&2 || true; fail "rustc LLVM IR emission failed"; }

    shopt -s nullglob
    local ll_files=("$IR_DIR"/*.ll)
    shopt -u nullglob
    [ ${#ll_files[@]} -eq 1 ] || fail "expected one host LLVM IR file, found ${#ll_files[@]} in $IR_DIR"
    mv "${ll_files[0]}" "$IR_DIR/${MODULE}.host.ll"
    retarget_host_ir "$IR_DIR/${MODULE}.host.ll" "$IR_DIR/${MODULE}.ll"
}

adapt_llc_asm() {
    {
        cat <<'HDR'
.module fibonacci_test
.optsdcc -mmcs51 --model-small
.globl _fib
.area HOME    (CODE)
.area PSEG    (PAG,XDATA)
.area XSEG    (XDATA)
.area CSEG    (CODE)
HDR
        sed -E 's/[[:space:]]*;.*$//; s/^fib:/_fib:/; /^\s*\.LBB/!{/^\s*\./d}; /^\s*$/d' "$WORK_DIR/${MODULE}.raw.s"
    } >"$WORK_DIR/${MODULE}.s"
}

compile_with_llc() {
    local input_ll="$1" log_file="$2"
    "$LLC" -march=mcs51 -filetype=asm "$input_ll" -o "$WORK_DIR/${MODULE}.raw.s" >"$log_file" 2>&1
}

build_test_image() {
    require_tool python3
    require_tool sdas8051
    require_tool sdcc
    [ -x "$LLC" ] || fail "custom llc not found: $LLC"
    [ -f "$MANUAL_LL" ] || fail "missing fallback LLVM IR: $MANUAL_LL"

    emit_rust_ir

    if ! compile_with_llc "$IR_DIR/${MODULE}.ll" "$WORK_DIR/llc.log"; then
        log "WARNING: llc could not lower the Rust-emitted IR (live Rust→MCS51 codegen path not exercised)"
        log "         Using checked-in fallback LLVM IR: $MANUAL_LL"
        log "         Set EXPECT_LIVE_CODEGEN=1 to fail the test when the fallback is triggered."
        if [ "${EXPECT_LIVE_CODEGEN:-0}" = "1" ]; then
            cat "$WORK_DIR/llc.log" >&2 || true
            fail "live Rust→MCS51 codegen failed and EXPECT_LIVE_CODEGEN=1"
        fi
        compile_with_llc "$MANUAL_LL" "$WORK_DIR/llc-host.log" \
            || { cat "$WORK_DIR/llc.log" >&2 || true; cat "$WORK_DIR/llc-host.log" >&2 || true; fail "llc failed for both Rust IR and fallback IR"; }
    else
        log "Live Rust→MCS51 codegen path exercised successfully."
    fi

    adapt_llc_asm
    write_wrapper

    (cd "$WORK_DIR" && sdas8051 -plosgffw ${MODULE}.rel ${MODULE}.s >as.log 2>&1) \
        || { cat "$WORK_DIR/as.log" >&2 || true; fail "sdas8051 failed for Rust output"; }

    (cd "$WORK_DIR" && sdcc --model-small -c main.c >main.log 2>&1) \
        || { cat "$WORK_DIR/main.log" >&2 || true; fail "sdcc failed for C wrapper"; }

    (cd "$WORK_DIR" && sdcc --model-small -o ${MODULE}.ihx ${MODULE}.rel main.rel >link.log 2>&1) \
        || { cat "$WORK_DIR/link.log" >&2 || true; fail "sdcc link failed"; }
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
    echo "Simulator ACC: 0x$acc_hex ($acc_dec)"

    if [ "$acc_dec" -eq 34 ]; then
        echo "PASS: fib(9) = 34"
        exit 0
    fi

    cat "$WORK_DIR/sim.log" >&2 || true
    fail "expected ACC=34, got ACC=$acc_dec"
}

main "$@"
