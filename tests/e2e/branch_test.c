/* Phase 2 e2e: conditional branch — clamp(200) returns 42.
 * Exercises unsigned comparison (icmp ugt) → SUBB/JC/LJMP instructions. */
unsigned char clamp(unsigned char x) {
    if (x > 100) return 42;
    return x;
}
int main(void) {
    return clamp(200);   /* 200 > 100, so returns 42 */
}
