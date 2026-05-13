/* Phase 2 e2e: bitwise AND — mask(0xFF) = 0xFF & 0x2A = 42.
 * Exercises the MCS51 `anl` instruction via a single-argument function. */
unsigned char mask(unsigned char x) {
    return x & 0x2A;   /* 255 & 42 = 42 */
}
int main(void) {
    return mask(0xFF);
}
