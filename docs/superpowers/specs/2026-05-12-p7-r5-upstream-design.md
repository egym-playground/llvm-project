# MCS51 LLVM Backend — P7 + R5 Upstream Preparation Design

**Date:** 2026-05-12  
**Status:** Approved, implementation starting  
**Depends on:** P1–P6, R1–R4 complete (46/46 lit tests, 5 e2e tests green)

---

## 1. Scope

This document covers two parallel tracks plus immediate deferred fixes from the P5a–R4 staff review:

| Track | Phase | Deliverable |
|-------|-------|-------------|
| A | Deferred fixes | TT-4, TT-5, CS-2, CN-2, CS-5 resolved in existing worktree |
| B | P7 | Fork of `llvm/llvm-project` with `feat/mcs51-backend` branch, clang-format clean, RFC draft |
| C | R5 | Fork of `rust-lang/rust` with Tier 3 target spec for `mcs51-unknown-none-elf` |

**Not in scope:** Actual RFC submission, Discourse thread, or PR review engagement (deferred to human contributor).

---

## 2. Track A — Deferred Staff Review Fixes

### TT-4: Fragile RET-search in `run_mul16_test.sh`

**Problem:** `find_ret_addr` searches a 0x100-byte window from `_main` for the first `RET` opcode. If `__mulhi3` is linked within 256 bytes after `_main`, the search hits `__mulhi3`'s RET and the test passes vacuously.

**Fix:** Extract the actual return address of `main` from the linker map file (`.map`) rather than scanning opcodes. sdcc generates a `.map` file; parse `_main` symbol size or find the `RET` via disassembly of just the `main` symbol range using `sdas8051`/`objdump`.

Alternative: restructure the test to check the call ABI independently — verify that the argument registers contain the expected values before the call, not just that ACC=42 at exit.

### TT-5: Property tests for `mcs51-builtins`

Add a `tests/` module in `crates/mcs51-builtins/` (native Rust, runs on host via `cargo test`):

**Invariants to cover (using `proptest` or `quickcheck`):**
- `__umulhi3(a, b) == (a as u16).wrapping_mul(b as u16)` for all u16 pairs (oracle: Rust native)
- `__mulhi3(a, b) == (a as i16).wrapping_mul(b as i16)` for all i16 pairs
- `__udivhi3(a, b) == a / b` for all b ≠ 0
- `__umodhi3(a, b) == a % b` for all b ≠ 0  
- `__divhi3(a, b) == a / b` (signed) for all b ≠ 0, result fits i16
- `__modhi3(a, b) == a % b` (signed), C99 sign semantics
- `__ashlhi3(a, n) == a.wrapping_shl(n as u32)` for n in 0..16
- `__lshrhi3(a, n) == a.wrapping_shr(n as u32)` for n in 0..16
- `__ashrhi3(a, n) == a.wrapping_shr(n as u32)` (arithmetic) for n in 0..16
- Division identity: `(a / b) * b + (a % b) == a` (both signed and unsigned)
- Multiply commutativity: `__mulhi3(a, b) == __mulhi3(b, a)`

Use `proptest` crate (host-only, `[dev-dependencies]`). Functions are `unsafe extern "C"` — call via safe wrapper in the test module.

### CS-2: Libcall DAG chain discarded

**Problem:** `lowerI16LibCallOp` calls `makeLibCall(...).first` and discards `.second` (the new chain). This breaks DAG ordering for any memory-bearing node after a libcall.

**Fix:** Thread the chain through:
```cpp
auto [Result, Chain] = DAG.makeLibCall(DAG, LC, MVT::i16, Args, CallOptions, DL, Op.getOperand(0));
return DAG.getNode(ISD::MERGE_VALUES, DL, Op->getVTList(), Result, Chain);
```
Or if the operation has no chain operand (pure arithmetic), document that it's safe. Verify by inspecting whether `ISD::MUL`/`ISD::UDIV` carry a chain in the DAG.

### CN-2: `FeatureSFRPaging` dead stub

**Decision:** Remove rather than partially implement. `FeatureSFRPaging` is declared, has a `HasSFRPaging` accessor, but is never read by any lowering code. Dead features mislead future contributors.

**Fix:** Remove `FeatureSFRPaging` definition from `MCS51.td`, remove `HasSFRPaging` field from `MCS51Subtarget.h/cpp`. Add a `TODO` comment near `FeatureC8051` noting SFR paging as a future extension point.

### CS-5: Misleading cross-term variable names in `mul.rs`

Rename `cross_lo`/`cross_hi` to `cross_a_lo_b_hi` / `cross_a_hi_b_lo` for clarity in the schoolbook multiply algorithm.

---

## 3. Track B — P7: LLVM Upstream Preparation

### 3.1 Fork strategy

```
llvm/llvm-project  →  gh repo fork  →  (user)/llvm-project
Branch: feat/mcs51-backend
Base: llvm/llvmorg-19.1.0 tag (same as our development base)
```

The fork is created via `gh repo fork llvm/llvm-project --clone=false`. The existing MCS51 backend is applied as a patch series on top of the fork's `llvmorg-19.1.0` tag.

### 3.2 Code quality requirements for upstreaming

LLVM contribution requirements beyond what we have:

| Requirement | Current state | Action |
|-------------|---------------|--------|
| `clang-format -style=llvm` compliance | Unknown — not checked | Run clang-format on all `.cpp`/`.h`/`.td` in `llvm/lib/Target/MCS51/` |
| Variable naming: CamelCase locals | Likely mixed | Audit and fix |
| No `#include` of internal LLVM headers that aren't in the public API | Unknown | Audit includes |
| MC layer tests (encoding/decoding round-trip) | Absent — only CodeGen lit tests | Add `llvm/test/MC/MCS51/` tests |
| Asm parser tests | Absent | Add basic inline asm parsing tests |
| `llvm/unittests/` coverage | Absent | Add at least one unittest for any non-trivial logic |
| Clang driver integration | Absent | Add `-target mcs51-unknown-none-elf` driver support stub |

### 3.3 RFC draft

Write `docs/llvm-rfc-mcs51.md` containing:
- Target overview: MCS-51 (8051) family, Silicon Labs C8051F410 as reference chip
- Motivation: open-source Keil C51 alternative; embedded education; SDCC compatibility layer
- Prior art: AVR backend (fully upstreamed), llvm-z80 (community fork)
- Current status: 46 lit tests, 5 e2e tests in uCSim, full i8/i16 arithmetic, ISR, globals
- Known limitations: no 32-bit, no floating point, no SJMP relaxation, no SDCC libc yet
- Maintenance commitment: prototype, seeking co-maintainers
- Test infrastructure: uCSim + sdcc toolchain, CI instructions

### 3.4 Commit structure

The upstreaming branch uses a clean linear history (squash/rebase from our development branch):
1. `[MCS51] Initial backend skeleton (target registration, data layout, empty subtarget)`
2. `[MCS51] Add i8 arithmetic instructions and register allocator`
3. `[MCS51] Add idata/xdata memory model and address spaces`
4. `[MCS51] Add branches, comparisons, and function calls`
5. `[MCS51] Add ISR prologue/epilogue and global variables`
6. `[MCS51] Add i16 arithmetic via carry-chain and software builtins`
7. `[MCS51] Add C8051F410 sub-target and SFR header`

---

## 4. Track C — R5: Rust Tier 3 Target Preparation

### 4.1 Fork strategy

```
rust-lang/rust  →  gh repo fork  →  (user)/rust
Branch: feat/mcs51-tier3-target
Base: latest stable tag (1.78 or current nightly tag)
```

### 4.2 Tier 3 acceptance criteria

Per [Rust target policy](https://doc.rust-lang.org/nightly/rustc/target-tier-policy.html), Tier 3 requires:
- Target spec file in `compiler/rustc_target/src/spec/targets/mcs51_unknown_none_elf.rs`
- Registration in `compiler/rustc_target/src/spec/mod.rs` (`supported_targets!` macro)
- No CI requirement (Tier 3 = best-effort)
- PR description demonstrating the backend exists and can compile `no_std` code

### 4.3 Target spec file

`compiler/rustc_target/src/spec/targets/mcs51_unknown_none_elf.rs`:
```rust
use crate::spec::{Cc, LinkerFlavor, PanicStrategy, RelocModel, Target, TargetOptions};

pub fn target() -> Target {
    Target {
        llvm_target: "mcs51-unknown-none-elf".into(),
        pointer_width: 16,
        data_layout: "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8".into(),
        arch: "mcs51".into(),
        options: TargetOptions {
            os: "none".into(),
            vendor: "unknown".into(),
            linker_flavor: LinkerFlavor::Gnu(Cc::No, Lld::No),
            panic_strategy: PanicStrategy::Abort,
            relocation_model: RelocModel::Static,
            emit_debug_gdb_scripts: false,
            has_rpath: false,
            position_independent_executables: false,
            ..Default::default()
        },
    }
}
```

### 4.4 Registration

In `compiler/rustc_target/src/spec/mod.rs`, add to `supported_targets!`:
```rust
("mcs51-unknown-none-elf", mcs51_unknown_none_elf),
```

### 4.5 Tracking issue template

Write `docs/rust-tier3-tracking-issue.md` as a draft GitHub issue body for when the PR is submitted.

---

## 5. Dependency Order

```
Track A (deferred fixes) — immediately parallel, all in existing worktree
    ↓ complete
Track B (P7) ║ Track C (R5) — parallel after A
    ↓ both complete
Staff review pass on P7+R5 work
    ↓
Commit summary + update README
```

Tracks B and C are independent of each other (different repos, different code). They can run in parallel.

---

## 6. Success Criteria

| Item | Done when |
|------|-----------|
| TT-4 | `run_mul16_test.sh` no longer depends on opcode-scan heuristic |
| TT-5 | `cargo test -p mcs51-builtins` runs ≥9 property test suites, all green |
| CS-2 | `lowerI16LibCallOp` threads chain; or documents it's safe not to |
| CN-2 | `FeatureSFRPaging` removed from codebase, 46/46 lit tests still pass |
| CS-5 | `cross_lo`/`cross_hi` renamed |
| P7 | `(user)/llvm-project:feat/mcs51-backend` exists with clean 7-commit history, clang-format clean, RFC draft committed |
| R5 | `(user)/rust:feat/mcs51-tier3-target` exists with target spec + registration + tracking issue draft |

---

## 7. Out of Scope

- Actual RFC submission to LLVM Discourse
- Opening PRs against `llvm/llvm-project` or `rust-lang/rust`
- CI green on the fork repos (Tier 3 has no CI requirement; LLVM CI requires bot access)
- TLA+ spec for ISelLowering dispatch table (explicitly deferred by user)
- `mcs51-alloc` allocator crate (R5 extension, not required for Tier 3)
- Hardware bring-up on real C8051F410 silicon
