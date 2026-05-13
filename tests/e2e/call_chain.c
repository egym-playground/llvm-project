/* Phase 2 e2e: nested function calls — add_two_fn(40) = 40+1+1 = 42.
 * Exercises lcall, single-register argument passing, and chained return
 * value forwarding through ACC. */
unsigned char add_one(unsigned char x) { return x + 1; }
unsigned char add_two_fn(unsigned char x) { return add_one(add_one(x)); }
int main(void) {
    return add_two_fn(40);   /* 40+1+1 = 42 */
}
