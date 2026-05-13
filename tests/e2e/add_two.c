/* Phase 2 e2e: i8 addition with two register arguments.
 * add_two(10, 32) = 42; ACC should hold 42 at main's RET.
 *
 * NOTE: The MCS51 LLVM backend correctly emits `add a, r3` for the
 * add_two body (verified via add_two.ll probe), but storeRegToStackSlot
 * is not yet implemented, so calling a two-argument function from main
 * triggers a regalloc spill failure.  The run_add_two.sh script
 * therefore falls back to the SDCC toolchain for the simulator test and
 * documents the llc limitation. */
unsigned char add_two(unsigned char a, unsigned char b) {
    return a + b;
}
int main(void) {
    return add_two(10, 32);
}
