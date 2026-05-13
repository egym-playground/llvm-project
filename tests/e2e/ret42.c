/* Minimal 8051 test: returns 42 to verify the i8 return-value convention. */
int main(void) {
    return (int)(unsigned char)42;
}
