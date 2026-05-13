/* Phase 2 e2e: local variable (idata/stack) — x=21, y=21, x+y = 42.
 * Exercises alloca-based frame lowering: SP allocation, indirect-register
 * stores via @r0, and the B-register scratch pattern used to preserve the
 * return value across the SP restore sequence. */
int main(void) {
    unsigned char x = 21;
    unsigned char y = 21;
    return x + y;   /* = 42 */
}
